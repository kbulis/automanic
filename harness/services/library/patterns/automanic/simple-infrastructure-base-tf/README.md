## Layout

- `infrastructure` is the terraform for the shared infrastructure every application builds on.
- `infrastructure/global` is the terraform for infrastructure kept once for every stage, like the `deploy` image's ecr repository.
- `deploy` builds the image that runs terraform and the deployment tooling.
- `docker-compose.yaml` runs that image as the `deploy` service, with `infrastructure` mounted at `/infrastructure` and `~/.aws` mounted read-only at `/root/.aws`.
- `unscaffold.sh` destroys every layer of a stage, ending with the global infrastructure.

## Prerequisites

- Docker with docker compose, which runs every deployment command, so terraform and the aws cli don't need to be installed locally.
- Aws credentials for account $account_id, either as keys (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` and, for temporary credentials, `AWS_SESSION_TOKEN`) or as a profile in `~/.aws` (`AWS_PROFILE`).
- An s3 bucket named `$company-infrastructure-state` in $state_bucket_region, which holds terraform state, whichever region the infrastructure deploys to, and must exist before the first deployment.

## Getting Started

1. **Build the deploy image**, from the repo root:

   ```sh
   IMAGE_TAG="local" docker compose build deploy
   ```

   The `deploy` image runs every deployment command in this readme, for the shared infrastructure and every application, and each passes `IMAGE_TAG="local"` to use this build. Without it, compose uses the `$project/deploy` image tagged `IMAGE_TAG` (`latest` by default) from the account's ecr registry, once it's been pushed there, or from `IMAGE_REPOSITORY` when set.

2. **Set up the root `.env`.** It already sets the region (`AWS_REGION`), $region, and the account id (`AWS_ACCOUNT_ID`), $account_id. Add your credentials, as a profile (`AWS_PROFILE`) or as keys (`AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY`, plus `AWS_SESSION_TOKEN` for temporary credentials), unless the default profile in `~/.aws` is the one to use.

   Docker compose reads `.env` from the directory it runs in, so this one configures the root `deploy` service. `.env.example` lists the same variables with sample values, and git ignores `.env`.

## Infrastructure

### Layers

Infrastructure deploys in layers, each keeping its own terraform state in the `$company-infrastructure-state` bucket. Apply writes a layer's state there, encrypted, and holds a lock file beside it while it runs, so two deployments of the same layer and stage can't overlap. Nothing is kept locally, so any machine with credentials picks up where the last deployment left off.

Each stage, like `dev` or `prod`, is a terraform workspace, and its name tags and names every resource. Stage names are lowercase letters only and can't be `default`, or `common`, the global infrastructure's workspace.

- **Global** (`infrastructure/global`) holds infrastructure kept once in the account rather than once per stage. It runs in the `common` workspace, with its state at `$project/$region/global/common/terraform.tfstate`:
  - An ecr repository, `$project/deploy`, holding the `deploy` image, so other machines and pipelines can pull it rather than build it. It scans each image when it's pushed, and expires an image a day after a newer push takes its tag.
- **Shared** (`infrastructure`) holds what every application in a stage builds on, with each stage's state at `$project/$region/shared/<stage>/terraform.tfstate`:
  - A vpc with a private and a public subnet in each of up to three availability zones, and a private endpoint that the private subnets reach s3 through without leaving the vpc.

### Deploying Infrastructure

Deploy a stage's layers in this order, here for the `dev` stage, each from the directory whose `deploy` service mounts it.

1. **Deploy the global infrastructure**, from the repo root:

   ```sh
   IMAGE_TAG="local" docker compose run --rm deploy plan /infrastructure/global common
   IMAGE_TAG="local" docker compose run --rm deploy apply /infrastructure/global common
   ```

   It's kept once for every stage, so apply it before the first stage that relies on it, and again only when it changes. It creates the repository the `deploy` image is pushed to, so the first apply always runs the local build.

2. **Push the deploy image**, from the repo root, when other machines or pipelines should run it without building it:

   ```sh
   IMAGE_TAG="latest" docker compose build deploy
   IMAGE_TAG="latest" docker compose run --rm -T --entrypoint aws deploy ecr get-login-password | docker login --username AWS --password-stdin $account_id.dkr.ecr.$region.amazonaws.com
   IMAGE_TAG="latest" docker compose push deploy
   ```

   It's optional, since every command in this readme works with a local build. `latest` is the tag compose uses when `IMAGE_TAG` isn't set; push again to replace it. The login lasts 12 hours, and pulling the image on another machine needs one too, from an aws cli installed there.

3. **Deploy the shared infrastructure** to the stage, from the repo root:

   ```sh
   IMAGE_TAG="local" docker compose run --rm deploy plan /infrastructure dev
   IMAGE_TAG="local" docker compose run --rm deploy apply /infrastructure dev
   ```

   Every application in the stage builds on it, reading its outputs from its state.

### Commands

The `deploy` service takes a command, a configuration path and a stage, and confirms the aws caller identity before doing anything. Run it from the directory whose `docker-compose.yaml` mounts the configuration at `/infrastructure`, the repo root for the shared and global infrastructure:

```sh
docker compose run --rm deploy <command> /infrastructure <stage> [now]
```

Each command but `nuke` initializes terraform and selects or creates the stage's workspace first. Add a trailing `now` to skip initializing when it's already done.

- `plan` shows what would change.
- `apply` makes the changes without prompting and prints the outputs as shell exports, with sensitive values masked.
- `outputs` writes the outputs to `outputs.vars`, for sourcing, and to `outputs.env`, for docker env files, in the configuration's directory. Both are gitignored, since they hold sensitive values in plain text.
- `destroy` removes the stage's resources without prompting, and then its workspace.
- `shell` opens a shell in the image with the stage's outputs loaded into its environment, upper-cased, like `$VPC_ID`, for running the aws cli or terraform by hand. A bare `shell`, without a configuration and stage, opens without them.
- `nuke /infrastructure` clears the local `.terraform` directory, so the next command initializes from scratch.

### Accessing Infrastructure

1. **Open the deploy shell** for the stage, from the directory of the layer to work with, here the shared infrastructure's, at the repo root:

   ```sh
   IMAGE_TAG="local" docker compose run --rm deploy shell /infrastructure dev
   ```

   The shell starts with the layer's outputs in its environment, like `$VPC_ID`, and its stage's workspace selected, so the aws cli and terraform are ready to use by hand. `outputs` writes the same outputs to files instead, for other tools.

## Teardown

Take a stage down in the reverse order it was built, here the `dev` stage. From the repo root, `IMAGE_TAG="local" ./unscaffold.sh dev` runs every destroy step below in order: each application's, then common's when there is one, then the shared infrastructure's and the global infrastructure's. Every destroy runs without prompting, and the global infrastructure is every stage's, so run it for the last stage only, once the steps that aren't destroys, like unpublishing releases, are done. It prints the docker compose version first, and stops there when docker compose isn't installed. It also stops at the first destroy that fails, leaving every layer the failed one builds on standing.

1. **Destroy the shared infrastructure** of the stage, from the repo root, once every application's infrastructure in the stage is gone:

   ```sh
   IMAGE_TAG="local" docker compose run --rm deploy destroy /infrastructure dev
   ```

2. **Destroy the global infrastructure**, from the repo root, only after every stage that relies on it is gone:

   ```sh
   IMAGE_TAG="local" docker compose run --rm deploy destroy /infrastructure/global common
   ```

   Destroying it deletes the `$project/deploy` repository and every image in it.

The `$company-infrastructure-state` bucket was made by hand and stays, holding every layer's state.
