output "s3_bucket_url" {
  description = "HTTPS URL of the S3 bucket used for Terraform remote state"
  value       = module.s3_backend.bucket_url
}

output "s3_bucket_name" {
  description = "Name of the S3 bucket used for Terraform remote state"
  value       = module.s3_backend.bucket_name
}

output "dynamodb_table_name" {
  description = "Name of the DynamoDB table used for Terraform state locking"
  value       = module.s3_backend.dynamodb_table_name
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = module.vpc.private_subnet_ids
}

output "ecr_repository_url" {
  description = "URL of the ECR repository"
  value       = module.ecr.repository_url
}

output "eks_cluster_name" {
  description = "Name of the EKS cluster"
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "API server endpoint of the EKS cluster"
  value       = module.eks.cluster_endpoint
}

output "eks_cluster_certificate_authority_data" {
  description = "Base64-encoded certificate authority data for the EKS cluster"
  value       = module.eks.cluster_certificate_authority_data
  sensitive   = true
}

output "eks_node_group_name" {
  description = "Name of the EKS managed node group"
  value       = module.eks.node_group_name
}

output "kubeconfig_command" {
  description = "Ready-to-run command that configures kubectl for the EKS cluster"
  value       = "aws eks update-kubeconfig --region us-west-2 --name ${module.eks.cluster_name}"
}

output "jenkins_namespace" {
  description = "Kubernetes namespace where Jenkins is installed"
  value       = module.jenkins.namespace
}

output "jenkins_release_name" {
  description = "Helm release name of Jenkins"
  value       = module.jenkins.release_name
}

output "jenkins_url_command" {
  description = "Command that prints the Jenkins LoadBalancer URL"
  value       = module.jenkins.jenkins_url_command
}

output "jenkins_admin_user" {
  description = "Jenkins administrator username"
  value       = var.jenkins_admin_user
}

output "jenkins_admin_password_command" {
  description = "Command that prints the Jenkins administrator password"
  value       = module.jenkins.jenkins_admin_password_command
}

output "argocd_namespace" {
  description = "Kubernetes namespace where Argo CD is installed"
  value       = module.argo_cd.namespace
}

output "argocd_release_name" {
  description = "Helm release name of Argo CD"
  value       = module.argo_cd.release_name
}

output "argocd_url_command" {
  description = "Command that prints the Argo CD LoadBalancer URL"
  value       = module.argo_cd.argocd_url_command
}

output "argocd_admin_password_command" {
  description = "Command that prints the initial Argo CD admin password"
  value       = module.argo_cd.argocd_admin_password_command
}

output "rds_mode" {
  description = "Database deployment mode: rds or aurora"
  value       = module.rds.mode
}

output "rds_endpoint" {
  description = "Writer endpoint of the RDS instance or Aurora cluster"
  value       = module.rds.endpoint
}

output "rds_reader_endpoint" {
  description = "Reader endpoint of the database"
  value       = module.rds.reader_endpoint
}

output "rds_port" {
  description = "Database port"
  value       = module.rds.port
}

output "rds_db_subnet_group_name" {
  description = "Name of the DB subnet group"
  value       = module.rds.db_subnet_group_name
}

output "rds_security_group_id" {
  description = "ID of the database security group"
  value       = module.rds.security_group_id
}

output "rds_parameter_group_name" {
  description = "Name of the RDS or Aurora parameter group"
  value       = module.rds.parameter_group_name
}

output "rds_arn" {
  description = "ARN of the RDS instance or Aurora cluster"
  value       = module.rds.arn
}

output "rds_id" {
  description = "ID of the RDS instance or Aurora cluster"
  value       = module.rds.id
}

output "rds_engine" {
  description = "Effective database engine after Aurora name mapping"
  value       = module.rds.engine
}
