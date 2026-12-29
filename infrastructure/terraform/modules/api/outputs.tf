output "security_group_id" {
  description = "Security group of the containers."
  value       = aws_security_group.api.id
}

output "load_balancer_dns_name" {
  description = "Address of the load balancer. It answers only to CloudFront."
  value       = aws_lb.this.dns_name
}

output "load_balancer_metric_name" {
  description = "Name of the load balancer in CloudWatch metrics."
  value       = aws_lb.this.arn_suffix
}

output "target_group_metric_name" {
  description = "Name of the target group in CloudWatch metrics."
  value       = aws_lb_target_group.api.arn_suffix
}

output "https" {
  description = "Whether CloudFront reaches the load balancer over HTTPS."
  value       = local.https
}

output "cluster_name" {
  description = "ECS cluster."
  value       = aws_ecs_cluster.this.name
}

output "service_name" {
  description = "ECS service."
  value       = aws_ecs_service.api.name
}

output "task_definition_arn" {
  description = "Newest version of the task definition."
  value       = aws_ecs_task_definition.api.arn
}

output "log_group_name" {
  description = "Log group of the API."
  value       = aws_cloudwatch_log_group.api.name
}
