terraform {
  backend "s3" {
    bucket               = "$company-infrastructure-state"
    workspace_key_prefix = "$project/$region/common"
    key                  = "terraform.tfstate"
    region               = "$state_bucket_region"
    use_lockfile         = true
    encrypt              = true
  }
}
