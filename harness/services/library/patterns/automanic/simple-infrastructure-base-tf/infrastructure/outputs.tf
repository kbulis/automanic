output "company" {
  description = "Shared variable"
  value       = var.company
}

output "project" {
  description = "Shared variable"
  value       = var.project
}

output "region" {
  description = "Shared variable"
  value       = var.region
}

output "default_tags" {
  description = "Shared provider default tags"
  value       = data.aws_default_tags.shared.tags
}

output "availability_zones" {
  description = "Shared availability zones, up to the first 3 of the region"
  value       = local.availability_zones
}

output "vpc_id" {
  description = "Shared execution vpc id"
  value       = aws_vpc.shared.id
}

output "vpc_cidr_block" {
  description = "Shared execution vpc cidr block"
  value       = aws_vpc.shared.cidr_block
}

output "private_subnets" {
  description = "Shared private subnet ids, ordered by availability zone"
  value       = [for zone in local.availability_zones : aws_subnet.private[zone].id]
}

output "private_subnets_cidr_blocks" {
  description = "Shared private subnet cidr blocks, ordered by availability zone"
  value       = [for zone in local.availability_zones : aws_subnet.private[zone].cidr_block]
}

output "public_subnets" {
  description = "Shared public subnet ids, ordered by availability zone"
  value       = [for zone in local.availability_zones : aws_subnet.public[zone].id]
}

output "private_route_table_ids" {
  description = "Shared private route table ids"
  value       = [aws_route_table.private.id]
}
