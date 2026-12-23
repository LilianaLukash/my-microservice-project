terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.35"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.17"
    }
  }
}

provider "aws" {
  region = "us-west-2"
}

data "aws_eks_cluster_auth" "this" {
  name = module.eks.cluster_name
}

provider "kubernetes" {
  host                   = module.eks.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority_data)
  token                  = data.aws_eks_cluster_auth.this.token
}

provider "helm" {
  kubernetes {
    host                   = module.eks.cluster_endpoint
    cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority_data)
    token                  = data.aws_eks_cluster_auth.this.token
  }
}

module "s3_backend" {
  source      = "./modules/s3-backend"
  bucket_name = "liliana-lukash-terraform-state-lesson-8-9"
  table_name  = "terraform-locks"
}

module "vpc" {
  source             = "./modules/vpc"
  vpc_cidr_block     = var.vpc_cidr_block
  public_subnets     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  private_subnets    = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]
  availability_zones = ["us-west-2a", "us-west-2b", "us-west-2c"]
  vpc_name           = "lesson-8-9-vpc"
  cluster_name       = "lesson-8-9-eks"
}

module "rds" {
  source = "./modules/rds"

  identifier                 = var.db_identifier
  use_aurora                 = var.use_aurora
  engine                     = var.db_engine
  engine_version             = var.db_engine_version
  instance_class             = var.db_instance_class
  multi_az                   = var.db_multi_az
  allocated_storage          = var.db_allocated_storage
  storage_type               = var.db_storage_type
  db_name                    = var.db_name
  username                   = var.db_username
  password                   = var.db_password
  port                       = var.db_port
  vpc_id                     = module.vpc.vpc_id
  subnet_ids                 = module.vpc.private_subnet_ids
  allowed_cidr_blocks        = [var.vpc_cidr_block]
  allowed_security_group_ids = var.db_allowed_security_group_ids
  parameter_group_family     = var.db_parameter_group_family
  db_parameters              = var.db_parameters
  aurora_instance_count      = var.aurora_instance_count
  backup_retention_period    = var.db_backup_retention_period
  skip_final_snapshot        = var.db_skip_final_snapshot
  deletion_protection        = var.db_deletion_protection
  apply_immediately          = var.db_apply_immediately
}

module "ecr" {
  source       = "./modules/ecr"
  ecr_name     = "lesson-8-9-ecr"
  scan_on_push = true
}

module "eks" {
  source             = "./modules/eks"
  cluster_name       = "lesson-8-9-eks"
  vpc_id             = module.vpc.vpc_id
  subnet_ids         = concat(module.vpc.public_subnet_ids, module.vpc.private_subnet_ids)
  private_subnet_ids = module.vpc.private_subnet_ids
  node_group_name    = "lesson-8-9-nodes"
  instance_types     = ["t3.medium"]
  desired_size       = 2
  min_size           = 1
  max_size           = 3
}

module "jenkins" {
  source = "./modules/jenkins"

  providers = {
    kubernetes = kubernetes
    helm       = helm
  }

  namespace              = "jenkins"
  chart_version          = "5.8.127"
  jenkins_admin_user     = var.jenkins_admin_user
  jenkins_admin_password = var.jenkins_admin_password
  ecr_repository_url     = module.ecr.repository_url
  github_repo_url        = var.github_repo_url
  github_branch          = var.github_branch

  depends_on = [module.eks]
}

module "argo_cd" {
  source = "./modules/argo_cd"

  providers = {
    kubernetes = kubernetes
    helm       = helm
  }

  namespace          = "argocd"
  chart_version      = "7.8.23"
  github_repo_url    = var.github_repo_url
  github_branch      = var.argocd_target_revision
  django_app_path    = "charts/django-app"
  django_namespace   = "django-app"
  ecr_repository_url = module.ecr.repository_url

  depends_on = [module.eks, module.jenkins]
}
