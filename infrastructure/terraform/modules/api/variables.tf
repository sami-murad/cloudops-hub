variable "name" {
  description = "Prefix for resource names."
  type        = string
}

variable "vpc_id" {
  description = "VPC of the API and the load balancer."
  type        = string
}

variable "public_subnet_ids" {
  description = "Subnets of the load balancer."
  type        = list(string)
}

variable "api_subnet_ids" {
  description = "Subnets of the containers."
  type        = list(string)
}

variable "assign_public_ip" {
  description = "Needed in public subnets, because there is no NAT Gateway."
  type        = bool
}

variable "image" {
  description = "Full image address in ECR with a fixed tag, never latest."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}\\.dkr\\.ecr\\.[a-z0-9-]+\\.amazonaws\\.com/[a-z0-9/_-]+(:[A-Za-z0-9._-]+|@sha256:[a-f0-9]{64})$", var.image)) && !endswith(var.image, ":latest")
    error_message = "Use an ECR image with a fixed tag or digest. The tag latest is not allowed."
  }
}

variable "tasks" {
  description = "Number of running containers. Each one is billed every second."
  type        = number

  validation {
    condition     = var.tasks >= 0 && var.tasks <= 4
    error_message = "Choose 0 to 4. The limit protects against an expensive typing mistake."
  }
}

variable "environment" {
  description = "Settings that are not secret."
  type        = map(string)
}

variable "secret_arns" {
  description = "Environment variable name => Parameter Store ARN."
  type        = map(string)
}

variable "permissions_boundary_arn" {
  description = "Upper limit for the permissions of the role that this module creates."
  type        = string
}

variable "origin_secret" {
  description = "Header value that only our CloudFront distribution sends."
  type        = string
  sensitive   = true
}

variable "certificate_arn" {
  description = "ACM certificate for HTTPS. Needs a domain. Null uses HTTP from CloudFront."
  type        = string
  default     = null
}

variable "log_days" {
  description = "Days to keep the logs."
  type        = number
}

variable "container_insights" {
  description = "Detailed container metrics. Paid."
  type        = bool
  default     = false
}

variable "protect" {
  description = "Block deletion of the load balancer."
  type        = bool
}
