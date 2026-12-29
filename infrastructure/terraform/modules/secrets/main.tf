# The values exist only while Terraform runs. "ephemeral" and "value_wo" (write-only) keep them
# out of the plan and the state file. Parameter Store is the only place that holds them.

ephemeral "random_password" "database" {
  length  = 40
  special = false
}

ephemeral "random_password" "jwt" {
  length  = 64
  special = false
}

resource "aws_ssm_parameter" "database_password" {
  name             = "${var.path}/database-password"
  description      = "PostgreSQL password of the API"
  type             = "SecureString"
  value_wo         = ephemeral.random_password.database.result
  value_wo_version = var.secret_version
}

resource "aws_ssm_parameter" "jwt_secret" {
  name             = "${var.path}/jwt-secret"
  description      = "Signs access tokens"
  type             = "SecureString"
  value_wo         = ephemeral.random_password.jwt.result
  value_wo_version = var.secret_version
}
