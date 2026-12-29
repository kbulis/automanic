output "efs_file_system_id" {
  description = "EFS file system for $purpose"
  value       = aws_efs_file_system.$volume.id
}

output "efs_access_point_id" {
  description = "EFS access point for $purpose"
  value       = aws_efs_access_point.$volume.id
}

output "efs_dns_name" {
  description = "EFS file system dns name for $purpose"
  value       = aws_efs_file_system.$volume.dns_name
}
