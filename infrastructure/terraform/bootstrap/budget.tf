# Budgets send emails. They do not stop spending.
resource "aws_budgets_budget" "monthly" {
  name         = "cloudops-hub-monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_budget)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  # Count the real price. If credits were included, the total would stay at zero and no alert
  # would arrive until the credits were gone.
  cost_types {
    include_credit = false
    include_refund = false
  }

  dynamic "notification" {
    for_each = [["ACTUAL", 20], ["ACTUAL", 50], ["ACTUAL", 100], ["FORECASTED", 100]]

    content {
      comparison_operator        = "GREATER_THAN"
      notification_type          = notification.value[0]
      threshold                  = notification.value[1]
      threshold_type             = "PERCENTAGE"
      subscriber_email_addresses = [var.alert_email]
    }
  }
}
