output "dashboard_name" {
  description = "CloudWatch dashboard."
  value       = aws_cloudwatch_dashboard.this.dashboard_name
}

output "alarm_count" {
  description = "Number of alarms. The free quota is 10 for the whole account."
  value       = length(aws_cloudwatch_metric_alarm.this)
}
