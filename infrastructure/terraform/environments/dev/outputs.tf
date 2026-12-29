output "url" {
  description = "Public address of the application."
  value       = module.stack.url
}

output "deployment" {
  description = "Names that the deployment script needs."
  value       = module.stack.deployment
}
