# Six alarms, one custom metric and one dashboard. The CloudWatch free quota covers 10 alarms,
# 10 custom metrics and 3 dashboards a month for the whole account.

# Alarm messages contain names and numbers, not user data.
#trivy:ignore:AVD-AWS-0095
resource "aws_sns_topic" "alarms" {
  name = "${var.name}-alarms"
}

resource "aws_sns_topic_subscription" "email" {
  count = var.alarm_email == null ? 0 : 1

  topic_arn = aws_sns_topic.alarms.arn
  protocol  = "email"
  endpoint  = var.alarm_email
}

# The API writes JSON logs, so CloudWatch can count errors by their level.
resource "aws_cloudwatch_log_metric_filter" "errors" {
  name           = "${var.name}-api-errors"
  log_group_name = var.log_group_name
  pattern        = "{ $.level = \"ERROR\" }"

  metric_transformation {
    namespace     = "CloudOpsHub"
    name          = "${var.name}-api-errors"
    value         = "1"
    default_value = "0"
  }
}

locals {
  alb = { LoadBalancer = var.load_balancer, TargetGroup = var.target_group }
  ecs = { ClusterName = var.cluster_name, ServiceName = var.service_name }
  rds = { DBInstanceIdentifier = var.database_identifier }

  alarms = {
    unhealthy = {
      description = "At least one API container fails its health check."
      namespace   = "AWS/ApplicationELB", metric = "UnHealthyHostCount", dimensions = local.alb
      statistic   = "Maximum", comparison = "GreaterThanThreshold", threshold = 0, periods = 3
    }
    server-errors = {
      description = "The API returned more than 5 server errors in 5 minutes."
      namespace   = "AWS/ApplicationELB", metric = "HTTPCode_Target_5XX_Count", dimensions = local.alb
      statistic   = "Sum", comparison = "GreaterThanThreshold", threshold = 5, periods = 1, period = 300
    }
    logged-errors = {
      description = "The API logged an unexpected error."
      namespace   = "CloudOpsHub", metric = "${var.name}-api-errors", dimensions = {}
      statistic   = "Sum", comparison = "GreaterThanThreshold", threshold = 0, periods = 1, period = 300
    }
    memory = {
      description = "The API uses more than 85% of its memory."
      namespace   = "AWS/ECS", metric = "MemoryUtilization", dimensions = local.ecs
      statistic   = "Average", comparison = "GreaterThanThreshold", threshold = 85, periods = 5
    }
    database-storage = {
      description = "The database has less than 2 GB of free storage."
      namespace   = "AWS/RDS", metric = "FreeStorageSpace", dimensions = local.rds
      statistic   = "Minimum", comparison = "LessThanThreshold", threshold = 2 * 1024 * 1024 * 1024, periods = 5
    }
    database-credits = {
      description = "The database has almost no CPU credits left. Extra use is billed."
      namespace   = "AWS/RDS", metric = "CPUCreditBalance", dimensions = local.rds
      statistic   = "Minimum", comparison = "LessThanThreshold", threshold = 20, periods = 3, period = 300
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "this" {
  for_each = local.alarms

  alarm_name          = "${var.name}-${each.key}"
  alarm_description   = each.value.description
  namespace           = each.value.namespace
  metric_name         = each.value.metric
  dimensions          = each.value.dimensions
  statistic           = each.value.statistic
  comparison_operator = each.value.comparison
  threshold           = each.value.threshold
  period              = lookup(each.value, "period", 60)
  evaluation_periods  = each.value.periods
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alarms.arn]
  ok_actions          = [aws_sns_topic.alarms.arn]
}

data "aws_region" "current" {}

resource "aws_cloudwatch_dashboard" "this" {
  dashboard_name = var.name

  dashboard_body = jsonencode({
    widgets = [for index, widget in [
      {
        title = "Requests and errors"
        metrics = [
          ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", var.load_balancer, { stat = "Sum" }],
          [".", "HTTPCode_Target_4XX_Count", ".", ".", { stat = "Sum" }],
          [".", "HTTPCode_Target_5XX_Count", ".", ".", { stat = "Sum" }],
        ]
      },
      {
        title = "Response time (seconds)"
        metrics = [
          ["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", var.load_balancer, { stat = "p50" }],
          ["...", { stat = "p95" }],
        ]
      },
      {
        title = "API processor and memory (%)"
        metrics = [
          ["AWS/ECS", "CPUUtilization", "ClusterName", var.cluster_name, "ServiceName", var.service_name],
          [".", "MemoryUtilization", ".", ".", ".", "."],
        ]
      },
      {
        title = "Database processor (%) and connections"
        metrics = [
          ["AWS/RDS", "CPUUtilization", "DBInstanceIdentifier", var.database_identifier],
          [".", "DatabaseConnections", ".", ".", { yAxis = "right" }],
        ]
      },
      ] : {
      type       = "metric"
      x          = (index % 2) * 12
      y          = floor(index / 2) * 6
      width      = 12
      height     = 6
      properties = merge(widget, { region = data.aws_region.current.region, period = 60, view = "timeSeries" })
    }]
  })
}
