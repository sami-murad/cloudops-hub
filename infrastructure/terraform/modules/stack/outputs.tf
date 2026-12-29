output "url" {
  description = "Public address of the application."
  value       = module.frontend.url
}

output "deployment" {
  description = "Names that the deployment script needs."
  value = {
    bucket            = module.frontend.bucket_name
    distribution      = module.frontend.distribution_id
    cluster           = module.api.cluster_name
    service           = module.api.service_name
    task_definition   = module.api.task_definition_arn
    log_group         = module.api.log_group_name
    subnets           = module.network.api_subnet_ids
    security_group    = module.api.security_group_id
    assign_public_ip  = var.production_grade ? "DISABLED" : "ENABLED"
    database          = module.database.identifier
    nat_gateway_count = module.network.nat_gateway_count
  }
}
