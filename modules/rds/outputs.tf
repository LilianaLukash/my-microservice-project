output "endpoint" {
  description = "Writer endpoint hostname of the RDS instance or Aurora cluster"
  value       = try(aws_rds_cluster.this[0].endpoint, aws_db_instance.this[0].address, null)
}

output "reader_endpoint" {
  description = "Reader endpoint hostname. For Aurora this is the cluster reader endpoint; for RDS it matches the instance address"
  value       = try(aws_rds_cluster.this[0].reader_endpoint, aws_db_instance.this[0].address, null)
}

output "port" {
  description = "Database port"
  value       = try(aws_rds_cluster.this[0].port, aws_db_instance.this[0].port, local.effective_port)
}

output "mode" {
  description = "Deployment mode: aurora or rds"
  value       = var.use_aurora ? "aurora" : "rds"
}

output "db_subnet_group_name" {
  description = "Name of the shared DB subnet group"
  value       = aws_db_subnet_group.this.name
}

output "security_group_id" {
  description = "ID of the database security group"
  value       = aws_security_group.this.id
}

output "parameter_group_name" {
  description = "Name of the RDS parameter group or Aurora cluster parameter group"
  value       = try(aws_rds_cluster_parameter_group.this[0].name, aws_db_parameter_group.this[0].name, null)
}

output "arn" {
  description = "ARN of the RDS instance or Aurora cluster"
  value       = try(aws_rds_cluster.this[0].arn, aws_db_instance.this[0].arn, null)
}

output "id" {
  description = "ID of the RDS instance or Aurora cluster"
  value       = try(aws_rds_cluster.this[0].id, aws_db_instance.this[0].id, null)
}

output "engine" {
  description = "Effective database engine after Aurora name mapping"
  value       = local.effective_engine
}

output "username" {
  description = "Master username of the database"
  value       = var.username
}

output "db_name" {
  description = "Initial database name"
  value       = var.db_name
}
