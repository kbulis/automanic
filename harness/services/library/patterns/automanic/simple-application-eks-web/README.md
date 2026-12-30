## Layout

- `$application/Dockerfile` builds the $application application's image, which serves `$application/src`, the static site, with `serve`; `$application/.dockerignore` keeps everything else in `$application` out of the build.
- `docker-compose.yaml` also builds the $application image, as its `$application` service, named for the image's repository in the account's ecr registry, runs it locally and pushes it there.
- `$application/infrastructure/charts/$application` is the chart that runs the $application application on the stage's eks cluster: a deployment, a service and an ingress, joined to the `services` umbrella beside it.

## Getting Started

1. **Run the $application application locally**, to try it before deploying:

   ```sh
   docker compose up --build $application
   ```

   Run it from the repo root. It serves `$application/src` at http://localhost:8000; edit the files there and run it again to see them.

## Infrastructure

### Layers

- **Global**:
  - An ecr repository, `$project/$application`, holding the $application application's images for every stage, so an image built and pushed once can be published to any stage. It scans each image when it's pushed, and expires an image a day after a newer push takes its tag.

### Deploying Infrastructure

1. **Deploy the global infrastructure**

   Apply it again once the $application application is added, before its first image is pushed, since it creates the repository the push goes to.

## Applications

The $application application is a static website: the files in `$application/src`, served by `serve`, in an image built from `$application/Dockerfile` and pushed to the `$project/$application` ecr repository. On the cluster, it runs two pods behind the `$application` service, which the `$application` ingress routes https to through the cluster's shared load balancer, at `https://$application-<namespace>.<stage>.$project.$ingress_domain`, one host per release, covered by the stage's wildcard certificate, with its dns record kept by external-dns.

## Deployment

### Deploying Applications

1. **Build and push the $application image**, from the repo root, tagged with the stage it's for, here `dev`:

   ```sh
   IMAGE_TAG="dev" docker compose build deploy $application
   IMAGE_TAG="dev" docker compose run --rm -T --entrypoint aws deploy ecr get-login-password | docker login --username AWS --password-stdin $account_id.dkr.ecr.$region.amazonaws.com
   IMAGE_TAG="dev" docker compose push $application
   ```

   `IMAGE_TAG` tags both images, so every later command given the same tag runs the `deploy` image just built, and only the application has to be pushed. Tag with the stage's name, or `latest`, and push again to replace it; the login lasts 12 hours.

2. **Publish the `services` chart**

   ```sh
   cd $application
   NAMESPACE="dev" DEPLOY_DETAILS="local deployment $(date '+%Y-%m-%d %H:%M:%S')" IMAGE_TAG="dev" docker compose run --rm deploy publish /infrastructure dev $project $application services
   ```

   `IMAGE_TAG` is the tag the image was pushed with, which the deployment runs. `DEPLOY_DETAILS` annotates the pods, so a new value on each publish replaces them, pulling the image again, as after pushing the same tag; the same value leaves them running. The common release with the same `NAMESPACE` has to be published first, since it holds the ingress class the site's ingress names.

### Accessing Services

1. **Open the $application site** of a release, here `dev` in the `dev` stage, at https://$application-dev.dev.$project.$ingress_domain.

   The first release with an ingress in the stage creates the cluster's load balancer, which takes a few minutes, and its dns record can take a few more to resolve. From the deploy shell, `kubectl get ingress --namespace $application-dev` shows the load balancer's address once it exists, and external-dns's logs, under Accessing Infrastructure, show the record it wrote.

## Teardown

1. **Unpublish every release**

   Unpublishing a release removes its ingress, which takes its host off the shared load balancer and its dns record out of the zone; the load balancer goes when the stage's last ingress does.

2. **Destroy the global infrastructure**

   Destroying it deletes the $application repository and every image in it.
