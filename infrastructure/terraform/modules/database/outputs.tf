output "address" {
  description = "Host name of the database."
  value       = aws_db_instance.this.address
}

output "identifier" {
  description = "Name of the database server."
  value       = aws_db_instance.this.identifier
}

output "database_name" {
  description = "Name of the database inside the server."
  value       = aws_db_instance.this.db_name
}

output "username" {
  description = "Database user of the API."
  value       = aws_db_instance.this.username
}
