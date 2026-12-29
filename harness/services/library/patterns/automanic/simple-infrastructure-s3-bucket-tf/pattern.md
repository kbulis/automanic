## Summary
Terraform for an s3 bucket that one application owns, one per stage, for whatever the application needs to store, like uploads or exports. It is a facet of `simple-infrastructure-application-tf`: it depends on that pattern and adds a bucket, and an output naming it, to the application's infrastructure, with its part of the readme at the repo root.

## Structure
Compose this pattern into each application the spec includes it in, once for each bucket the spec names for that application: place its `application` directory as that application's directory and set `$application` to that application's name and `$bucket` to the bucket's name each time. Unlike other patterns, it can be composed more than once for the same application; its entries in `.automanic` are told apart by their `application` and `bucket` values together.

Its files add to the application's `infrastructure` module and create none of their own: the bucket, its public access block and the precondition on its name go in `main.tf`, its output in `outputs.tf`, and `variables.tf` declares the `var.project` and `var.application` it uses. Those are the application pattern's variables, so merge each into the application's declaration, keeping its validations. `main.tf` also declares the `local.stage` it names the bucket with, exactly as the application pattern declares it, so it merges into the application pattern's declaration and the module keeps one. The bucket also uses the application pattern's `random_string.random` without declaring it again, so the application pattern must be composed first. Every bucket in the application shares the one `random_string.random`, kept apart by `$bucket` in its name.

The bucket is named `<project>-<application>-<stage>-<bucket>-<random>`. Bucket names are global across aws accounts, so the random suffix keeps a stage's bucket name from colliding with one taken elsewhere, and the project, application and stage keep this project's buckets apart from each other. Its precondition checks the name's length at plan; it goes in `terraform_data.preconditions`, merged into the application pattern's declaration as that pattern describes, once for each bucket. The aws provider's default tags, merged in the application pattern, tag it like every other resource the application creates.

The bucket blocks public access through its own `aws_s3_bucket_public_access_block`, rather than relying on the aws default, so that terraform puts the block back if it is turned off outside terraform; keep it. Otherwise the bucket takes the aws defaults for new buckets: acls disabled and objects encrypted with s3-managed keys. It sets `force_destroy`, so `destroy` deletes the bucket with every object in it, with nothing done first, rather than failing while it holds any; copy out the objects that matter before destroying the stage.

`outputs.tf` adds `bucket_name_$bucket`, the bucket's name, so `apply` and `outputs` print it and `publish` exports it as `BUCKET_NAME_<BUCKET>` for chart values. Resources that reach the bucket from the base layer's private subnets go through its s3 gateway endpoint, so their security groups need https egress to the region's s3 prefix list.

`README.md` is this pattern's contribution to the repo readme, written as the sections of the `simple-repo-mono` readme it fills in, after the application pattern's contribution to each: the bucket and its output, added to the application's layer under Layers, and what destroying deletes of it, added to the application pattern's step destroying the application's infrastructure, under Teardown. Composed once per bucket, each adds its own contribution to the same sections.

## Adaptation
The following variables should be defined by spec and applied as string replacements:  
$project
$application
$bucket
$purpose

Project and application are the application pattern's, follow its rules and take the same values. Bucket must be lowercase letters only, since it forms the terraform resource name, the output name and part of the bucket name, and must differ from any other bucket composed into the same application. Purpose is a short plain-text phrase completing "s3 bucket for", like `user uploads`, without quotes or `$`, since it lands in a terraform string. S3 caps bucket names at 63 characters, so project, application, stage and bucket together can't exceed 54 letters; the precondition refuses a longer name when the stage is planned, before anything is created.
