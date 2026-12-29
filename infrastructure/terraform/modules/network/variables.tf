variable "name" {
  description = "Prefix for resource names."
  type        = string
}

variable "cidr" {
  description = "Address range of the VPC. A /16 leaves room for every subnet."
  type        = string
  default     = "10.20.0.0/16"
}

variable "private_api" {
  description = "Put the API in private subnets behind NAT Gateways. Costs about 66 USD a month."
  type        = bool
}
