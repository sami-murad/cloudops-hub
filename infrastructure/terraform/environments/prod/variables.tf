variable "image" {
  description = "API image in ECR with a fixed tag."
  type        = string
}

variable "alarm_email" {
  description = "Receives alarms. Put it in terraform.tfvars, which Git ignores."
  type        = string
  default     = null
}

variable "domain" {
  description = "Names and certificates. See modules/stack/variables.tf."
  type = object({
    website                      = string
    api_origin                   = string
    cloudfront_certificate_arn   = string
    loadbalancer_certificate_arn = string
  })
}
