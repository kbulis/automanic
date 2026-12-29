output "cluster_name" {
  description = "Shared eks cluster the application publishes to"
  value       = data.terraform_remote_state.shared.outputs.cluster_name
}

output "cluster_manager_role_arn" {
  description = "Shared eks cluster admin role that publish assumes"
  value       = data.terraform_remote_state.shared.outputs.cluster_manager_role_arn
}

output "ingress_stage_domain" {
  description = "Domain the application's release hosts fall one label under"
  value       = data.terraform_remote_state.shared.outputs.ingress_stage_domain
}
