## Layout

- `common` is the common application, beside every application on the stage's eks cluster, holding what they share: terraform in `common/infrastructure`, applied once per stage, and charts in `common/infrastructure/charts`, published once per release, deployed by its own `deploy` service, from `common/docker-compose.yaml`.
- `$application/infrastructure/charts/services` is the helm chart `publish` deploys the $application application to the stage's eks cluster with, an umbrella holding the application's other charts, beside it, as its dependencies, with the values they share in its `values.yaml`.

## Getting Started

1. **Set up `common/.env`.** It already sets the same region (`AWS_REGION`), $region, and account id (`AWS_ACCOUNT_ID`), $account_id, as the root `.env`. Add the same credentials as the root's, preferably as a profile (`AWS_PROFILE`) rather than a second copy of keys.

   It configures the common application's `deploy` service, as each application's `.env` configures its own. `common/.env.example` lists the same variables with sample values, and git ignores `common/.env`.

## Infrastructure

### Layers

- **common** (`common/infrastructure`) is what every application on the stage's eks cluster shares, with each stage's state at `$project/$region/common/<stage>/terraform.tfstate`. Like an application's, it reads the shared infrastructure's outputs for the same stage, passes the cluster's name and manager role, and the stage's ingress domain and certificate, through as its own `cluster_name`, `cluster_manager_role_arn`, `ingress_stage_domain` and `ingress_certificate_arn` outputs, and holds an ssm parameter, `/$project/common/<stage>/variables`, which `publish` reads. Patterns that need something applications share add it here, with the charts that deploy it. Its infrastructure is applied once per stage, but its charts are published once per release, into `common-<namespace>`, for the applications published with the same `NAMESPACE`. Each of its releases holds an ingress class, named `common-<namespace>` too: every application that serves web traffic names its release's class in its Ingress, with `ingressClassName: common-{{ .Values.global.namespace }}`. The classes share one group, `shared`, so every Ingress of every release shares one internet-facing application load balancer, which serves the stage's wildcard certificate, so an Ingress names no certificate of its own. A load balancer routes to at most 100 services, counted across every release, a limit aws doesn't raise. Each Ingress asks for listeners on 80 and 443, with `alb.ingress.kubernetes.io/listen-ports: '[{"HTTP": 80}, {"HTTPS": 443}]'`, and redirects http to https, with `alb.ingress.kubernetes.io/ssl-redirect: '443'`. Auto mode creates the load balancer for the first Ingress and deletes it after the last. External-dns, in the shared infrastructure, points each host an Ingress names at it, in the public hosted zone the host falls under.
- **$application**:
  - Its link to the stage's eks cluster: it passes the cluster's name and manager role through as its own `cluster_name` and `cluster_manager_role_arn` outputs, so `publish`, `unpublish` and the deploy shell find the cluster, and reach it as the manager role, from the $application application's outputs.
  - The stage's ingress domain, passed through as its own `ingress_stage_domain` output, which charts read as `global.ingressDomain`: a release's host is its namespace one label under it, `$application-<namespace>.<stage>.$project.<ingress domain>`, written in an Ingress as `{{ .Release.Namespace }}.{{ .Values.global.ingressDomain }}`.
  - An ssm parameter, `/$project/$application/<stage>/variables`, encrypted, holding the variables every release in the stage shares, which `publish` reads.

### Deploying Infrastructure

1. **Deploy the common infrastructure** to the stage, from `common`, once the shared infrastructure is applied there, before any application's:

   ```sh
   cd common
   IMAGE_TAG="local" docker compose run --rm deploy plan /infrastructure dev
   IMAGE_TAG="local" docker compose run --rm deploy apply /infrastructure dev
   ```

   Every stage with a cluster has it, even while nothing has been added to it.

### Commands

- `publish /infrastructure <stage> $project <application> <chart>` deploys an application's helm chart, usually `services`, from its `infrastructure/charts/<chart>`, to the stage's cluster as a release named for the chart, in the `<application>-<namespace>` namespace, with `NAMESPACE` set in the environment. It fills in `infrastructure/charts/services/values.yaml` from the stage's ssm parameter, the application's outputs and the environment, for whichever chart it deploys, and reaches the cluster as the manager role.
- `unpublish /infrastructure <stage> $project <application> <chart>` uninstalls a published chart's release from the same namespace and, once no other release is left in it, deletes the namespace, waiting until whatever kubernetes created in aws for it, like load balancers, is gone.

### Accessing Infrastructure

1. **Open the deploy shell**

   Open it from `common` to load the common application's outputs instead.

## Deployment

### Deploying Applications

To deploy the common application for a release, here `dev` in the `dev` stage, before any other application's:

1. **Publish the common release**, from `common`, once the common infrastructure is applied to the stage:

   ```sh
   cd common
   NAMESPACE="dev" IMAGE_TAG="local" docker compose run --rm deploy publish /infrastructure dev $project common services
   ```

   `NAMESPACE` names the release, and is the one its applications are published with, so each release has a common of its own, here in `common-dev`, holding what its applications share, like the ingress class their Ingresses name. A stage like sandbox holds one for each of its releases. Publish it again whenever something is added to it. Every release shares the cluster's one load balancer, so keep its settings, in the `ingress` chart, the same in all of them: one that differs, like another `scheme`, stops auto mode updating the load balancer for every release. It runs as your own credentials, which must be allowed to assume the cluster manager role.

To deploy the $application application to a stage, here `dev`:

1. **Deploy the stage's infrastructure**, the shared, the common and then the $application application's, as under Deploying Infrastructure, and publish the common release with the same `NAMESPACE`, as under the common application's procedure.

2. **Set the stage's variables**, if releases need any. The ssm parameter `/$project/$application/dev/variables` holds them, one `KEY=value` per line, without spaces in a value. It starts as `STAGE=dev`; keep at least one line, and don't put `NAMESPACE` in it, since it would override every release's. Overwrite it from the deploy shell; later applies keep what you write:

   ```sh
   cd $application
   IMAGE_TAG="local" docker compose run --rm deploy shell /infrastructure dev
   aws ssm put-parameter --name "/$project/$application/dev/variables" --type SecureString --overwrite --value "$(printf 'STAGE=dev\nEXAMPLE=value')"
   ```

3. **Publish the `services` chart**, which deploys the $application application's charts as one release:

   ```sh
   cd $application
   NAMESPACE="dev" IMAGE_TAG="local" docker compose run --rm deploy publish /infrastructure dev $project $application services
   ```

   `NAMESPACE` names the release, usually after the branch it comes from, in lowercase letters, digits and `-`. `publish` deploys into `$application-<namespace>`, so a stage like sandbox can hold many releases while dev holds only `dev`. It runs as your own credentials, which must be allowed to assume the cluster manager role.

## Teardown

1. **Unpublish every release** of the $application application in the stage, from `$application`, for each `NAMESPACE` it was published with:

   ```sh
   cd $application
   NAMESPACE="dev" IMAGE_TAG="local" docker compose run --rm deploy unpublish /infrastructure dev $project $application services
   ```

   Removing a namespace's last release deletes the namespace, and with it whatever kubernetes created in aws for it, so the stage's infrastructure can be destroyed after.

2. **Destroy the $application infrastructure**

   Destroying it deletes the stage's ssm parameter, with any variables written to it.

3. **Unpublish every common release** in the stage, from `common`, for each `NAMESPACE` it was published with, once every other application's release with that `NAMESPACE` is unpublished:

   ```sh
   cd common
   NAMESPACE="dev" IMAGE_TAG="local" docker compose run --rm deploy unpublish /infrastructure dev $project common services
   ```

   What it holds is shared by the release's applications, like the ingress class their Ingresses name. Removing the class while an Ingress still names it stops auto mode updating the load balancer for every release in the stage, and can leave the load balancer behind; publishing the common release again puts the class back. To take down one release and keep the stage, unpublish its applications and then its common release, and stop there.

4. **Destroy the common infrastructure** of the stage, from `common`, once every other application's infrastructure in the stage is gone, before the shared infrastructure:

   ```sh
   cd common
   IMAGE_TAG="local" docker compose run --rm deploy destroy /infrastructure dev
   ```

   Destroying it deletes the stage's common ssm parameter.
