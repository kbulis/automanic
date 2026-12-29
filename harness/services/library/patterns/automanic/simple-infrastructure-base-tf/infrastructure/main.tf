locals {
  stage = terraform.workspace
}

resource "terraform_data" "stage" {
  lifecycle {
    precondition {
      condition     = terraform.workspace != "default"
      error_message = "Select a stage workspace; default shares its state key across layers."
    }
    precondition {
      condition     = terraform.workspace != "common"
      error_message = "Select a stage workspace; common is kept for infrastructure/global."
    }
  }
}

provider "aws" {
  region              = var.region
  allowed_account_ids = [var.account_id]
  default_tags {
    tags = {
      "Company"     = var.company
      "Project"     = var.project
      "Application" = "shared"
      "Environment" = local.stage
      "Terraformed" = true
    }
  }
}

data "aws_default_tags" "shared" {
}

data "aws_availability_zones" "available" {
  state = "available"
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  zone_limit         = 3
  availability_zones = slice(sort(data.aws_availability_zones.available.names), 0, min(local.zone_limit, length(data.aws_availability_zones.available.names)))
}

resource "aws_vpc" "shared" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = {
    Name = "${var.project}-${local.stage}-vpc"
  }
}

resource "aws_default_security_group" "shared" {
  vpc_id = aws_vpc.shared.id
  tags = {
    Name = "${var.project}-${local.stage}-default"
  }
}

resource "aws_subnet" "public" {
  for_each          = { for index, zone in local.availability_zones : zone => index }
  vpc_id            = aws_vpc.shared.id
  availability_zone = each.key
  cidr_block        = cidrsubnet(aws_vpc.shared.cidr_block, 8, each.value + 1 + local.zone_limit)
  tags = {
    Name = "${var.project}-${local.stage}-public-${each.key}"
  }
}

resource "aws_subnet" "private" {
  for_each          = { for index, zone in local.availability_zones : zone => index }
  vpc_id            = aws_vpc.shared.id
  availability_zone = each.key
  cidr_block        = cidrsubnet(aws_vpc.shared.cidr_block, 8, each.value + 1)
  tags = {
    Name = "${var.project}-${local.stage}-private-${each.key}"
  }
}

resource "aws_internet_gateway" "shared" {
  vpc_id = aws_vpc.shared.id
  tags = {
    Name = "${var.project}-${local.stage}-igw"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.shared.id
  tags = {
    Name = "${var.project}-${local.stage}-public"
  }
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.shared.id
}

resource "aws_route_table_association" "public" {
  for_each       = aws_subnet.public
  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.shared.id
  tags = {
    Name = "${var.project}-${local.stage}-private"
  }
}

resource "aws_route_table_association" "private" {
  for_each       = aws_subnet.private
  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}

resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.shared.id
  service_name      = "com.amazonaws.${var.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private.id]
  tags = {
    Name = "${var.project}-${local.stage}-vpc-endpoint-s3"
  }
}
