# The complete application. dev and prod use this same module, so they cannot drift apart.

data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

locals {
  project = "cloudops-hub"
  name    = "${local.project}-${var.environment}"
}

# Proves that a request came through our CloudFront distribution. CloudFront stores this value
# in its settings, so unlike the other secrets it is also in the Terraform state.
resource "random_password" "origin" {
  length  = 48
  special = false
}

module "network" {
  source = "../network"

  name        = local.name
  private_api = var.production_grade
}

module "secrets" {
  source = "../secrets"

  path           = "/${local.project}/${var.environment}"
  secret_version = var.secret_version
}

module "database" {
  source = "../database"

  name                     = local.name
  vpc_id                   = module.network.vpc_id
  subnet_ids               = module.network.database_subnet_ids
  client_security_group_id = module.api.security_group_id
  password_parameter_arn   = module.secrets.database_password_arn
  password_version         = module.secrets.version
  multi_az                 = var.production_grade
  backup_days              = var.production_grade ? 14 : 1
  protect                  = var.production_grade
}

module "api" {
  source = "../api"

  name              = local.name
  vpc_id            = module.network.vpc_id
  public_subnet_ids = module.network.public_subnet_ids
  api_subnet_ids    = module.network.api_subnet_ids
  assign_public_ip  = !var.production_grade
  image             = var.image
  tasks             = var.production_grade ? 2 : 1
  origin_secret     = random_password.origin.result

  # Created once for the account. See the bootstrap folder.
  permissions_boundary_arn = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:policy/${local.project}-boundary"

  certificate_arn = try(var.domain.loadbalancer_certificate_arn, null)
  log_days        = var.production_grade ? 90 : 7
  protect         = var.production_grade

  environment = {
    APP_ENV             = "production"
    LOG_LEVEL           = "INFO"
    DB_HOST             = module.database.address
    DB_PORT             = "5432"
    DB_SSLMODE          = "require"
    POSTGRES_DB         = module.database.database_name
    POSTGRES_USER       = module.database.username
    TRUSTED_PROXY_COUNT = "2" # CloudFront and the load balancer
  }

  secret_arns = {
    JWT_SECRET        = module.secrets.jwt_secret_arn
    POSTGRES_PASSWORD = module.secrets.database_password_arn
  }
}

module "frontend" {
  source = "../frontend"

  name            = local.name
  bucket_name     = "${local.name}-web-${data.aws_caller_identity.current.account_id}"
  delete_files    = !var.production_grade
  api_origin      = var.domain == null ? module.api.load_balancer_dns_name : var.domain.api_origin
  api_https       = var.domain != null
  origin_secret   = random_password.origin.result
  domain_name     = try(var.domain.website, null)
  certificate_arn = try(var.domain.cloudfront_certificate_arn, null)
}

module "monitoring" {
  source = "../monitoring"

  name                = local.name
  alarm_email         = var.alarm_email
  load_balancer       = module.api.load_balancer_metric_name
  target_group        = module.api.target_group_metric_name
  cluster_name        = module.api.cluster_name
  service_name        = module.api.service_name
  database_identifier = module.database.identifier
  log_group_name      = module.api.log_group_name
}
