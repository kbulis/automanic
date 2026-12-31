## Prerequisites

- A public route 53 hosted zone named `$ingress_domain` in the account, which every stage's web hosts fall under, at `<host>.<stage>.$project.$ingress_domain`, and which its certificate is validated in.
- An iam user for pipelines to deploy as, only when `cicd_user` in `infrastructure/variables.tf` names one. It must exist in the account before the shared infrastructure is planned. The cluster manager role trusts it, which gives it the cluster; for the rest of a publish, its own policies must let it read the state bucket and the applications' ssm parameters, and push to the project's ecr repositories if it builds images.

## Infrastructure

### Layers

- **Shared**:
  - An eks cluster, `$project-<stage>-cluster`, that the applications' services run on; read it from the `cluster_name` output rather than spelling it out. It starts at kubernetes 1.37 and stays in standard support: aws upgrades the control plane on its own when a version's standard support ends, so a stage never pays the extended support rate, and replaces the cluster's nodes to match.
  - Eks auto mode, which runs the cluster's nodes in the private subnets, reaching the internet and aws services through the nat gateway. There are no nodes to size or count: when pods can't be scheduled, auto mode launches the cheapest on-demand c, m or r instance, generation 5 or newer, that holds what they request, and when nodes are empty or underused, it moves their pods and removes them. It sizes nodes by requests, not by use, so set cpu and memory requests on every container. Nothing caps how many nodes it launches, so scaling a deployment up adds nodes until its pods fit. Auto mode also provides the cluster's networking, dns, ebs volumes and load balancers. The nodes and the control plane share the security group eks creates for the cluster, in the `cluster_security_group_id` output, so a resource that serves pods allows ingress from it.
  - The efs csi driver, so a pod mounts an efs volume, like one an application's infrastructure creates, by claiming a persistent volume whose `volumeHandle` names the file system and its access point. The driver's controller acts as the role in the `cluster_identity_role_arn` output, through eks pod identity, to look up file systems and manage access points; mounting needs no role, so leave the `iam` mount option off persistent volumes. A pod has efs only when it claims an efs volume.
  - Metrics-server, which collects each pod's cpu and memory use, so an application scales with load by adding a horizontal pod autoscaler to its chart: the autoscaler changes the deployment's replica count against its containers' requests, and auto mode adds or removes nodes to fit the replicas. Without one, the replica count stays where the chart sets it.
  - External-dns, which keeps a route 53 record for each host an application's Ingress names, pointing at the load balancer auto mode creates for it, in the account's public hosted zone the host falls under, and deletes the record when the Ingress goes. The zone has to exist already. It marks each record it makes with a txt record naming the cluster, and changes only records it made, so records made by hand, or by another stage's cluster in the same zone, are left alone. It acts as the role in the `cluster_dns_role_arn` output, which can change only `A`, `AAAA` and `TXT` records.
  - Container logs, shipped by the amazon cloudwatch observability add-on: Fluent Bit on every node sends each container's output to the `/aws/containerinsights/<cluster>/application` log group, one log stream per container on each node, and the nodes' kubelet and container runtime logs to `/dataplane` and their system logs to `/host`. The groups keep logs for 400 days and go with the stage when it's destroyed. Only logs are shipped: the add-on's container insights metrics, application signals and otlp endpoint are off. It acts as the role in the `cluster_logs_role_arn` output. Logs cost $0.50 per gb ingested and $0.03 per gb a month stored, beyond cloudwatch's free 5 gb a month, and the add-on's agent requests 250m of cpu and 128Mi of memory on every node, which auto mode sizes nodes by.
  - Control plane logs, which eks sends to the `/aws/eks/<cluster>/cluster` log group: the audit log, requests made to the cluster's kubernetes api, with who made each, what it touched and whether it was allowed, in the `kube-apiserver-audit` streams, and the authenticator log, each iam sign-in to the cluster, in the `authenticator` streams. The group keeps logs for 400 days and goes with the stage when it's destroyed. Nothing runs on the nodes for them, and they cost the same per gb as the container logs; the audit log grows with the requests made, those the cluster's own controllers make included, so check its size once the stage has run for a while.
  - A wildcard certificate, for `*.<stage>.$project.$ingress_domain`, that serves every application's hosts in the stage: each release's host is its namespace, `<application>-<namespace>`, under the domain in the `ingress_stage_domain` output, like `web-dev.dev.$project.$ingress_domain`, so adding an application or a release never changes it. Its arn is the `ingress_certificate_arn` output.

### Deploying Infrastructure

1. **Deploy the shared infrastructure**

   The first apply to a stage creates its cluster, which takes 10 to 15 minutes. In some accounts, eks refuses one of the region's availability zones for the cluster, and the apply fails with `UnsupportedAvailabilityZoneException`, naming the zones it supports; change `local.availability_zones` in `infrastructure` to skip the refused zone, then apply again. The apply also waits until acm issues the stage's ingress certificate, validated by a record it writes in the `$ingress_domain` zone, usually a few minutes; it fails if the zone doesn't exist. The cluster costs $0.10 an hour, and each node its ec2 price plus auto mode's management fee, on top of the nat gateway.

### Accessing Infrastructure

1. **Open the deploy shell**

   When the layer's outputs name a cluster, as the shared infrastructure's do, the shell also logs kubectl and helm in to it. It reaches the cluster as the role in the `cluster_manager_role_arn` output, the only role with access to its api, as cluster admin; not even whoever applies the stage has access, since applying needs none. Any principal in the stage's account that's allowed to assume the role reaches the cluster through it, so your credentials need that permission. The user that `cicd_user` in `infrastructure/variables.tf` names, if any, doesn't: the role trusts it by name. The api is reachable from inside the vpc and, publicly, from $cluster_public_access_cidrs.

2. **Inspect the cluster**, in that shell:

   ```sh
   kubectl get nodes
   kubectl get pods --all-namespaces
   kubectl top pods --all-namespaces
   helm list --all-namespaces
   kubectl logs --namespace external-dns deployment/external-dns
   aws logs tail /aws/containerinsights/$CLUSTER_NAME/application --since 10m --follow
   aws logs tail /aws/eks/$CLUSTER_NAME/cluster --log-stream-name-prefix kube-apiserver-audit --since 10m
   aws logs tail /aws/eks/$CLUSTER_NAME/cluster --log-stream-name-prefix authenticator --since 10m
   ```

   `kubectl top` reads the same metrics a horizontal pod autoscaler scales by. External-dns's logs say which records it changed, and name a host it skipped because no public hosted zone in the account matches it. Every pod's output reaches the `application` log group within seconds, and keeps it after the pod is gone; `aws logs tail` follows it, and `--filter-pattern '"<application>-dev"'` narrows it to one release's namespace. The last two show the audit and authenticator logs. Everyone reaches the cluster as the cluster manager role, so the audit log names that role rather than the person; cloudtrail records who assumed it, and when.

## Teardown

1. **Destroy the shared infrastructure**

   Destroying the vpc fails while load balancers, and the network interfaces and security groups they hold, are still in it, and ebs volumes outlive the cluster. So first remove everything kubernetes created in aws for the stage, from every application: `unpublish` every release, as each application's own Teardown steps do, and delete every service of type `LoadBalancer`, ingress and ebs-backed persistent volume claim made by hand. External-dns deletes each ingress's route 53 records as it goes, while the cluster still runs; a record it leaves behind is marked by a txt record naming the cluster, and can be deleted by hand once the cluster is gone. Destroying the stage deletes its ingress certificate, which acm refuses while a load balancer still uses it, another reason to unpublish everything first. It also deletes the stage's container and control plane log groups with every log in them, the audit log included, so export any you want to keep first.
