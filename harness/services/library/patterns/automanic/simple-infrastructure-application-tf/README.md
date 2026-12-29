## Layout

- `$application/infrastructure` is the terraform for the $application application's own infrastructure, built on the shared infrastructure.
- `$application/docker-compose.yaml` runs the `deploy` image as the $application application's own `deploy` service, with `$application/infrastructure` mounted at `/infrastructure`.

## Getting Started

1. **Set up `$application/.env`.** It already sets the same region (`AWS_REGION`), $region, and account id (`AWS_ACCOUNT_ID`), $account_id, as the root `.env`. Add the same credentials as the root's, preferably as a profile (`AWS_PROFILE`) rather than a second copy of keys, unless the default profile in `~/.aws` is the one to use.

   Docker compose reads `.env` from the directory it runs in, so this one configures the $application application's `deploy` service, which runs the image built at the root rather than building its own. `$application/.env.example` lists the same variables with sample values, and git ignores `$application/.env`.

## Infrastructure

### Layers

- **$application** (`$application/infrastructure`) is the $application application's own infrastructure, with each stage's state at `$project/$region/$application/<stage>/terraform.tfstate`. It reads the shared infrastructure's outputs for the same stage, like its vpc and private subnets, from the shared state, and tags everything it creates with the application's name.

### Deploying Infrastructure

1. **Deploy the $application infrastructure** to the stage, from `$application`, once the shared infrastructure is applied there:

   ```sh
   cd $application
   IMAGE_TAG="local" docker compose run --rm deploy plan /infrastructure dev
   IMAGE_TAG="local" docker compose run --rm deploy apply /infrastructure dev
   ```

   It can't plan a stage until the shared infrastructure has been applied to that stage.

### Accessing Infrastructure

1. **Open the deploy shell**

   Open it from `$application` to load the $application application's outputs instead.

## Teardown

1. **Destroy the $application infrastructure** of the stage, from `$application`, before the shared infrastructure:

   ```sh
   cd $application
   IMAGE_TAG="local" docker compose run --rm deploy destroy /infrastructure dev
   ```
