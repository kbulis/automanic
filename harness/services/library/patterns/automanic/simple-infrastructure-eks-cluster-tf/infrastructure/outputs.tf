output "cluster_name" {
  description = "Shared eks cluster name"
  value       = aws_eks_cluster.shared.name
}

output "cluster_endpoint" {
  description = "Shared eks cluster api endpoint"
  value       = aws_eks_cluster.shared.endpoint
}

output "cluster_certificate_authority" {
  description = "Shared eks cluster certificate authority data, base64 encoded"
  value       = aws_eks_cluster.shared.certificate_authority[0].data
}

output "cluster_security_group_id" {
  description = "Shared eks cluster security group id, used by its control plane and nodes"
  value       = aws_eks_cluster.shared.vpc_config[0].cluster_security_group_id
}

output "cluster_manager_role_arn" {
  description = "Shared eks cluster admin role, for principals in the account to assume"
  value       = aws_iam_role.cluster_manager.arn
}

output "cluster_identity_role_arn" {
  description = "Shared eks pod identity role, for the efs csi driver"
  value       = aws_iam_role.cluster_identity.arn
}

output "cluster_dns_role_arn" {
  description = "Shared eks pod identity role, for external-dns"
  value       = aws_iam_role.cluster_dns.arn
}

output "cluster_logs_role_arn" {
  description = "Shared eks pod identity role, for the cloudwatch observability add-on's log shipping"
  value       = aws_iam_role.cluster_logs.arn
}

output "ingress_stage_domain" {
  description = "Domain every release's host in the stage falls one label under"
  value       = local.ingress_stage_domain
}

output "ingress_certificate_arn" {
  description = "Shared wildcard certificate for every release's host in the stage, once issued"
  value       = aws_acm_certificate_validation.ingress.certificate_arn
}
