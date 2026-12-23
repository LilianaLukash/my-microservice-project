terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

locals {
  requested_engine = var.engine == "postgresql" ? "postgres" : var.engine

  effective_engine = var.use_aurora ? lookup(
    {
      postgres = "aurora-postgresql"
      mysql    = "aurora-mysql"
    },
    local.requested_engine,
    local.requested_engine
  ) : local.requested_engine

  is_mysql_engine = contains(["mysql", "aurora-mysql"], local.effective_engine)

  effective_port = var.port != null ? var.port : (local.is_mysql_engine ? 3306 : 5432)

  engine_version_parts = split(".", var.engine_version)

  derived_parameter_group_family = (
    local.effective_engine == "postgres" ? "postgres${local.engine_version_parts[0]}" :
    local.effective_engine == "aurora-postgresql" ? "aurora-postgresql${local.engine_version_parts[0]}" :
    local.effective_engine == "mysql" ? "mysql${local.engine_version_parts[0]}.${try(local.engine_version_parts[1], "0")}" :
    local.effective_engine == "aurora-mysql" ? "aurora-mysql${local.engine_version_parts[0]}.${try(local.engine_version_parts[1], "0")}" :
    "${local.effective_engine}${local.engine_version_parts[0]}"
  )

  effective_parameter_group_family = coalesce(var.parameter_group_family, local.derived_parameter_group_family)

  name_prefix = var.identifier

  common_tags = merge(
    {
      Name = var.identifier
    },
    var.tags
  )
}

resource "aws_db_subnet_group" "this" {
  name        = "${local.name_prefix}-subnet-group"
  description = "Subnet group for ${var.identifier}"
  subnet_ids  = var.subnet_ids

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-subnet-group"
  })
}

resource "aws_security_group" "this" {
  name        = "${local.name_prefix}-sg"
  description = "Allow database access to ${var.identifier}"
  vpc_id      = var.vpc_id

  dynamic "ingress" {
    for_each = length(var.allowed_cidr_blocks) > 0 ? [1] : []

    content {
      description = "Database access from allowed CIDR blocks"
      from_port   = local.effective_port
      to_port     = local.effective_port
      protocol    = "tcp"
      cidr_blocks = var.allowed_cidr_blocks
    }
  }

  dynamic "ingress" {
    for_each = length(var.allowed_security_group_ids) > 0 ? [1] : []

    content {
      description     = "Database access from allowed security groups"
      from_port       = local.effective_port
      to_port         = local.effective_port
      protocol        = "tcp"
      security_groups = var.allowed_security_group_ids
    }
  }

  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-sg"
  })
}
