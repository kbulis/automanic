locals {
  stage = terraform.workspace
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

resource "aws_eip" "nat" {
  domain = "vpc"
  tags = {
    Name = "${var.project}-${local.stage}-nat"
  }
}

resource "aws_nat_gateway" "shared" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[local.availability_zones[0]].id
  tags = {
    Name = "${var.project}-${local.stage}-nat"
  }
  depends_on = [aws_internet_gateway.shared]
}

resource "aws_route" "private_nat" {
  route_table_id         = aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.shared.id
}
