output "database_password_arn" {
  description = "Parameter that holds the database password."
  value       = aws_ssm_parameter.database_password.arn
}

output "jwt_secret_arn" {
  description = "Parameter that holds the token signing key."
  value       = aws_ssm_parameter.jwt_secret.arn
}

output "version" {
  description = "Changes when the secrets are replaced."
  value       = var.secret_version
}
