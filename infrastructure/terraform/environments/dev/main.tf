# About 0.07 USD an hour, or 51 USD a month. Deploy it for a session, then destroy it.
module "stack" {
  source = "../../modules/stack"

  environment      = "dev"
  production_grade = false
  image            = var.image
  alarm_email      = var.alarm_email
}
