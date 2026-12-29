variable "alert_email" {
  description = "Receives spending alerts. Not stored in Git."
  type        = string

  validation {
    condition     = can(regex("^[^@ ]+@[^@ ]+\\.[^@ ]+$", var.alert_email))
    error_message = "Enter an email address."
  }
}

variable "monthly_budget" {
  description = "Budget in USD for each month, before credits are used."
  type        = number
  default     = 10
}

variable "github_subject" {
  description = "Identity of the repository and environment in GitHub's token, with numeric IDs."
  type        = string

  validation {
    condition     = can(regex("^repo:[A-Za-z0-9-]+@[0-9]+/[A-Za-z0-9._-]+@[0-9]+:environment:aws-dev$", var.github_subject))
    error_message = "Expected repo:OWNER@ID/REPOSITORY@ID:environment:aws-dev without wildcards."
  }
}

variable "state_bucket" {
  description = "Bucket that holds the Terraform state."
  type        = string
}
