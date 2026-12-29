# NOT DEPLOYED. A tested design that shows what a real production environment would need.
# It would cost about 144 USD a month and requires a domain.
module "stack" {
  source = "../../modules/stack"

  environment      = "prod"
  production_grade = true
  image            = var.image
  domain           = var.domain
  alarm_email      = var.alarm_email
}
