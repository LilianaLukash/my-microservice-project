variable "vpc_cidr_block" {
  description = "CIDR block of the VPC; also used as the allowed source range for the database security group"
  type        = string
  default     = "10.0.0.0/16"
}

variable "use_aurora" {
  description = "When true, deploy Aurora; when false, deploy a standalone RDS instance"
  type        = bool
  default     = false
}

variable "db_identifier" {
  description = "Identifier of the RDS instance or Aurora cluster"
  type        = string
  default     = "lesson-db"
}

variable "db_engine" {
  description = "Database engine: postgres, mysql, aurora-postgresql, or aurora-mysql. Base names postgres/mysql are mapped automatically when use_aurora is true"
  type        = string
  default     = "postgres"
}

variable "db_engine_version" {
  description = "Database engine version"
  type        = string
  default     = "16.4"
}

variable "db_instance_class" {
  description = "Instance class for the RDS instance or Aurora cluster instances"
  type        = string
  default     = "db.t3.medium"
}

variable "db_multi_az" {
  description = "Enable Multi-AZ for a standalone RDS instance"
  type        = bool
  default     = false
}

variable "db_allocated_storage" {
  description = "Allocated storage in GiB for a standalone RDS instance"
  type        = number
  default     = 20
}

variable "db_storage_type" {
  description = "Storage type for a standalone RDS instance"
  type        = string
  default     = "gp3"
}

variable "db_name" {
  description = "Initial database name"
  type        = string
  default     = "appdb"
}

variable "db_username" {
  description = "Master username for the database"
  type        = string
  default     = "dbadmin"
}

variable "db_password" {
  description = "Master password for the database"
  type        = string
  sensitive   = true
  default     = "ChangeMe_DB_Pass123"
}

variable "db_port" {
  description = "Database port. Leave null to auto-select 5432 for PostgreSQL or 3306 for MySQL"
  type        = number
  default     = null
}

variable "db_allowed_security_group_ids" {
  description = "Additional security group IDs allowed to reach the database"
  type        = list(string)
  default     = []
}

variable "db_parameter_group_family" {
  description = "Optional parameter group family override. Leave null to derive it from engine and engine_version"
  type        = string
  default     = null
}

variable "db_parameters" {
  description = "Database parameters applied to the RDS parameter group or Aurora cluster parameter group"
  type = list(object({
    name         = string
    value        = string
    apply_method = optional(string, "immediate")
  }))
  default = [
    {
      name         = "max_connections"
      value        = "200"
      apply_method = "pending-reboot"
    },
    {
      name         = "log_statement"
      value        = "ddl"
      apply_method = "immediate"
    },
    {
      name         = "work_mem"
      value        = "4096"
      apply_method = "immediate"
    }
  ]
}

variable "aurora_instance_count" {
  description = "Number of Aurora cluster instances (1 = writer only, >= 2 adds readers)"
  type        = number
  default     = 1
}

variable "db_backup_retention_period" {
  description = "Backup retention period in days"
  type        = number
  default     = 7
}

variable "db_skip_final_snapshot" {
  description = "Skip the final snapshot when destroying the database"
  type        = bool
  default     = true
}

variable "db_deletion_protection" {
  description = "Enable deletion protection for the database"
  type        = bool
  default     = false
}

variable "db_apply_immediately" {
  description = "Apply database modifications immediately"
  type        = bool
  default     = true
}

variable "jenkins_admin_user" {
  description = "Jenkins administrator username"
  type        = string
  default     = "admin"
}

variable "jenkins_admin_password" {
  description = "Jenkins administrator password"
  type        = string
  sensitive   = true
  default     = "admin"
}

variable "github_repo_url" {
  description = "GitHub repository URL used by Jenkins and Argo CD"
  type        = string
  default     = "https://github.com/LilianaLukash/my-microservice-project.git"
}

variable "github_branch" {
  description = "Git branch that Jenkins uses for the pipeline job SCM"
  type        = string
  default     = "lesson-8-9"
}

variable "argocd_target_revision" {
  description = "Git revision that Argo CD syncs for the django-app Helm chart"
  type        = string
  default     = "main"
}
