variable "name" {
  description = "Prefix for resource names."
  type        = string
}

variable "vpc_id" {
  description = "VPC of the database."
  type        = string
}

variable "subnet_ids" {
  description = "Subnets without a route to the internet."
  type        = list(string)
}

variable "client_security_group_id" {
  description = "The only security group that may connect."
  type        = string
}

variable "password_parameter_arn" {
  description = "Parameter that holds the password."
  type        = string
}

variable "password_version" {
  description = "Increase together with the secret to change the password."
  type        = number
}

variable "instance_class" {
  description = "Size of the database server."
  type        = string
  default     = "db.t4g.micro"
}

variable "multi_az" {
  description = "Keep a standby copy in a second zone. Doubles the database price."
  type        = bool
}

variable "backup_days" {
  description = "Days to keep automatic backups."
  type        = number

  validation {
    condition     = var.backup_days >= 1 && var.backup_days <= 35
    error_message = "Keep backups for 1 to 35 days."
  }
}

variable "protect" {
  description = "Block deletion, and take a last snapshot when the database is deleted."
  type        = bool
}
