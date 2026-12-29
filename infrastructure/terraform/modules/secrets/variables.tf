variable "path" {
  description = "Path in Parameter Store, such as /cloudops-hub/dev."
  type        = string

  validation {
    condition     = can(regex("^/[a-z0-9/-]+[a-z0-9]$", var.path))
    error_message = "The path must start with / and must not end with /."
  }
}

variable "secret_version" {
  description = "Increase by one to replace both secrets. This signs everybody out."
  type        = number
  default     = 1
}
