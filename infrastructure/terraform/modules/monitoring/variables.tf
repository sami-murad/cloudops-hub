variable "name" {
  description = "Prefix for resource names."
  type        = string
}

variable "alarm_email" {
  description = "Receives alarms. AWS sends a confirmation link first. Null sends nothing."
  type        = string
  default     = null
}

variable "load_balancer" {
  description = "Metric name of the load balancer."
  type        = string
}

variable "target_group" {
  description = "Metric name of the target group."
  type        = string
}

variable "cluster_name" {
  description = "ECS cluster."
  type        = string
}

variable "service_name" {
  description = "ECS service."
  type        = string
}

variable "database_identifier" {
  description = "RDS server."
  type        = string
}

variable "log_group_name" {
  description = "Log group of the API."
  type        = string
}
