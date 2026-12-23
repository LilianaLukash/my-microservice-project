variable "identifier" {
  description = "Unique identifier for the RDS instance or Aurora cluster and related resources"
  type        = string
  default     = "lesson-db"
}

variable "use_aurora" {
  description = "When true, create an Aurora cluster; when false, create a standalone RDS instance"
  type        = bool
  default     = false
}

variable "engine" {
  description = "Database engine. Use postgres or mysql for RDS. For Aurora, use aurora-postgresql/aurora-mysql or the base names postgres/mysql (mapped automatically)"
  type        = string
  default     = "postgres"

  validation {
    condition     = contains(["postgres", "postgresql", "mysql", "aurora-postgresql", "aurora-mysql"], var.engine)
    error_message = "engine must be one of: postgres, postgresql, mysql, aurora-postgresql, aurora-mysql."
  }
}

variable "engine_version" {
  description = "Database engine version (for example 16.4 for PostgreSQL or 8.0.39 for MySQL)"
  type        = string
  default     = "16.4"
}

variable "instance_class" {
  description = "Instance class for the RDS instance or Aurora cluster instances"
  type        = string
  default     = "db.t3.medium"
}

variable "multi_az" {
  description = "Enable Multi-AZ deployment for a standalone RDS instance (ignored in Aurora mode)"
  type        = bool
  default     = false
}

variable "allocated_storage" {
  description = "Allocated storage in GiB for a standalone RDS instance (ignored in Aurora mode)"
  type        = number
  default     = 20

  validation {
    condition     = var.allocated_storage >= 20
    error_message = "allocated_storage must be at least 20 GiB."
  }
}

variable "storage_type" {
  description = "Storage type for a standalone RDS instance (gp2, gp3, io1, io2)"
  type        = string
  default     = "gp3"

  validation {
    condition     = contains(["gp2", "gp3", "io1", "io2", "standard"], var.storage_type)
    error_message = "storage_type must be one of: gp2, gp3, io1, io2, standard."
  }
}

variable "db_name" {
  description = "Name of the initial database created on the instance or cluster"
  type        = string
  default     = "appdb"
}

variable "username" {
  description = "Master username for the database"
  type        = string
  default     = "dbadmin"
}

variable "password" {
  description = "Master password for the database"
  type        = string
  sensitive   = true
  default     = "ChangeMe_DB_Pass123"
}

variable "port" {
  description = "Database port. When null, defaults to 5432 for PostgreSQL/Aurora PostgreSQL or 3306 for MySQL/Aurora MySQL"
  type        = number
  default     = null
}

variable "vpc_id" {
  description = "ID of the VPC where the database security group is created"
  type        = string
}

variable "subnet_ids" {
  description = "Private subnet IDs used by the DB subnet group (at least two Availability Zones)"
  type        = list(string)

  validation {
    condition     = length(var.subnet_ids) >= 2
    error_message = "subnet_ids must contain at least two subnet IDs in different Availability Zones."
  }
}

variable "allowed_cidr_blocks" {
  description = "CIDR blocks allowed to connect to the database port"
  type        = list(string)
  default     = []
}

variable "allowed_security_group_ids" {
  description = "Additional security group IDs allowed to connect to the database port"
  type        = list(string)
  default     = []
}

variable "parameter_group_family" {
  description = "Optional parameter group family override. When null, the family is derived from engine and engine_version (postgres16, mysql8.0, aurora-postgresql16, aurora-mysql8.0)"
  type        = string
  default     = null
}

variable "db_parameters" {
  description = "Database/cluster parameters applied through a dynamic parameter block. PostgreSQL static parameters such as max_connections must use apply_method = pending-reboot"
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
  description = "Number of Aurora cluster instances. 1 creates the writer; values >= 2 add reader replicas"
  type        = number
  default     = 1

  validation {
    condition     = var.aurora_instance_count >= 1
    error_message = "aurora_instance_count must be at least 1."
  }
}

variable "backup_retention_period" {
  description = "Number of days to retain automated backups"
  type        = number
  default     = 7

  validation {
    condition     = var.backup_retention_period >= 0 && var.backup_retention_period <= 35
    error_message = "backup_retention_period must be between 0 and 35 days."
  }
}

variable "skip_final_snapshot" {
  description = "Skip the final snapshot when the database is destroyed (convenient for homework and demos)"
  type        = bool
  default     = true
}

variable "deletion_protection" {
  description = "Enable deletion protection on the RDS instance or Aurora cluster"
  type        = bool
  default     = false
}

variable "apply_immediately" {
  description = "Apply modifications immediately instead of during the next maintenance window"
  type        = bool
  default     = true
}

variable "tags" {
  description = "Additional tags applied to all database resources"
  type        = map(string)
  default     = {}
}
