variable "environment" {
  description = "Short name of the environment."
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "Use dev or prod."
  }
}

variable "image" {
  description = "API image in ECR with a fixed tag."
  type        = string
}

variable "production_grade" {
  description = <<-TEXT
    false: lowest cost, one of everything, can be deleted completely.
    true:  two of everything, private containers, protected against deletion.
  TEXT
  type        = bool
}

variable "domain" {
  description = "Your own names and certificates. Null uses the free cloudfront.net address."
  type = object({
    website                      = string # app.example.com
    api_origin                   = string # origin.example.com, which must point to the load balancer
    cloudfront_certificate_arn   = string # in us-east-1
    loadbalancer_certificate_arn = string # in the region of this stack
  })
  default = null

  validation {
    condition     = !var.production_grade || var.domain != null
    error_message = "A production environment needs a domain, so that all traffic uses HTTPS."
  }
}

variable "alarm_email" {
  description = "Receives alarms."
  type        = string
  default     = null
}

variable "secret_version" {
  description = "Increase by one to replace the database password and the signing key."
  type        = number
  default     = 1
}
