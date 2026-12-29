variable "name" {
  description = "Prefix for resource names."
  type        = string
}

variable "bucket_name" {
  description = "S3 bucket for the React files. Must be unique across all of AWS."
  type        = string
}

variable "delete_files" {
  description = "Allow Terraform to delete the bucket while it still contains files."
  type        = bool
}

variable "api_origin" {
  description = "Host name of the load balancer, or your own name for it when HTTPS is used."
  type        = string
}

variable "api_https" {
  description = "Use HTTPS between CloudFront and the load balancer."
  type        = bool
}

variable "origin_secret" {
  description = "Header value that proves a request came through this distribution."
  type        = string
  sensitive   = true
}

variable "price_class" {
  description = "CloudFront locations. PriceClass_200 includes Asia and the Middle East."
  type        = string
  default     = "PriceClass_200"
}

variable "domain_name" {
  description = "Your own domain. Null uses the free cloudfront.net address."
  type        = string
  default     = null
}

variable "certificate_arn" {
  description = "ACM certificate in us-east-1 for domain_name."
  type        = string
  default     = null
}
