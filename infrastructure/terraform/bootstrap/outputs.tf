output "deploy_role_name" {
  description = "Role that GitHub Actions uses."
  value       = aws_iam_role.deploy.name
}

output "repository_name" {
  description = "Image repository."
  value       = aws_ecr_repository.api.name
}
