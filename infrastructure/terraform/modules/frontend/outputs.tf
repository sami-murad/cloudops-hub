output "bucket_name" {
  description = "Bucket for the React files."
  value       = aws_s3_bucket.this.id
}

output "distribution_id" {
  description = "Needed to clear the CloudFront cache after a deployment."
  value       = aws_cloudfront_distribution.this.id
}

output "url" {
  description = "Public address of the application."
  value       = "https://${coalesce(var.domain_name, aws_cloudfront_distribution.this.domain_name)}"
}
