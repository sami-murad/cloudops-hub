variable "image" {
  description = "API image in ECR with a fixed tag."
  type        = string
}

variable "alarm_email" {
  description = "Receives alarms. Put it in terraform.tfvars, which Git ignores."
  type        = string
  default     = null
}
