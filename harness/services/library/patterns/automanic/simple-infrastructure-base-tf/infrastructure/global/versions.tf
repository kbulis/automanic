terraform {
  required_version = "~> 1.17"

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9.1"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.4.2"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.8.1"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.70.0"
    }
  }
}
