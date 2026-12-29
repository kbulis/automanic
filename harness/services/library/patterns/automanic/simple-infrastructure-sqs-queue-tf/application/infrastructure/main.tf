locals {
  stage = terraform.workspace
}

resource "terraform_data" "preconditions" {
  lifecycle {
    precondition {
      condition     = length("${var.project}-${var.application}-${local.stage}-$queue-") + random_string.random.length <= 80
      error_message = "Shorten project, application, stage or queue; the $queue queue's name can't exceed 80 characters."
    }
  }
}

resource "aws_sqs_queue" "$queue" {
  name = "${var.project}-${var.application}-${local.stage}-$queue-${random_string.random.result}"
}
