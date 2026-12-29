output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.this.id
}

output "public_subnet_ids" {
  description = "Subnets for the load balancer."
  value       = [for subnet in aws_subnet.public : subnet.id]
}

output "database_subnet_ids" {
  description = "Subnets for PostgreSQL."
  value       = [for subnet in aws_subnet.database : subnet.id]
}

output "api_subnet_ids" {
  description = "Subnets for the API: private in prod, public in dev."
  value       = [for subnet in(var.private_api ? aws_subnet.api : aws_subnet.public) : subnet.id]
}

output "nat_gateway_count" {
  description = "Number of NAT Gateways. Each one is billed every hour."
  value       = length(aws_nat_gateway.this)
}
