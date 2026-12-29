## Summary
Terraform for an sqs queue that one application owns, one per stage, for work the application hands off to be done later, like jobs or events. It is a facet of `simple-infrastructure-application-tf`: it depends on that pattern and adds a queue, and an output locating it, to the application's infrastructure, with its part of the readme at the repo root.

## Structure
Compose this pattern into each application the spec includes it in, once for each queue the spec names for that application: place its `application` directory as that application's directory and set `$application` to that application's name and `$queue` to the queue's name each time. Unlike other patterns, it can be composed more than once for the same application; its entries in `.automanic` are told apart by their `application` and `queue` values together.

Its files add to the application's `infrastructure` module and create none of their own: the queue and the precondition on its name go in `main.tf`, its output in `outputs.tf`, and `variables.tf` declares the `var.project` and `var.application` it uses. Those are the application pattern's variables, so merge each into the application's declaration, keeping its validations. `main.tf` also declares the `local.stage` it names the queue with, exactly as the application pattern declares it, so it merges into the application pattern's declaration and the module keeps one. The queue also uses the application pattern's `random_string.random` without declaring it again, so the application pattern must be composed first. Every queue in the application shares the one `random_string.random`, kept apart by `$queue` in its name.

The queue is named `<project>-<application>-<stage>-<queue>-<random>`. Aws holds a deleted queue's name for 60 seconds, and the random suffix is replaced when a stage is destroyed, so a stage re-created right away doesn't wait for its old queue names; the project, application and stage keep this project's queues apart from each other. Its precondition checks the name's length at plan; it goes in `terraform_data.preconditions`, merged into the application pattern's declaration as that pattern describes, once for each queue. The aws provider's default tags, merged in the application pattern, tag it like every other resource the application creates.

The queue takes the aws defaults for new queues: a standard queue rather than fifo, with messages encrypted with sqs-managed keys, kept for four days and hidden for 30 seconds once received. It has no dead-letter queue, so a message that keeps failing is received again until it expires. `destroy` deletes the queue along with any messages still in it, so drain the queue before destroying a stage whose messages matter.

`outputs.tf` adds `queue_url_$queue`, the queue's url, which the aws sdks address a queue by, so `apply` and `outputs` print it and `publish` exports it as `QUEUE_URL_<QUEUE>` for chart values. The base layer has no endpoint for sqs, so resources that reach the queue from its private subnets go through the nat gateway of the `simple-infrastructure-vpc-nat-gateway-tf` facet, which the spec must compose for them, and their security groups need https egress to `0.0.0.0/0`. Resources outside the vpc, like a lambda function without a vpc configuration, reach the queue directly.

`README.md` is this pattern's contribution to the repo readme, written as the sections of the `simple-repo-mono` readme it fills in, after the application pattern's contribution to each: the queue and its output, added to the application's layer under Layers, and draining it, added to the application pattern's step destroying the application's infrastructure under Teardown. Composed once per queue, each adds its own contribution to the same sections.

## Adaptation
The following variables should be defined by spec and applied as string replacements:  
$project
$application
$queue
$purpose

Project and application are the application pattern's, follow its rules and take the same values. Queue must be lowercase letters only, since it forms the terraform resource name, the output name and part of the queue name, and must differ from any other queue composed into the same application. Purpose is a short plain-text phrase completing "sqs queue for", like `order events`, without quotes or `$`, since it lands in a terraform string. Sqs caps queue names at 80 characters, so project, application, stage and queue together can't exceed 71 letters; the precondition refuses a longer name when the stage is planned, before anything is created.
