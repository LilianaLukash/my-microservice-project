variable "namespace" {
  description = "Kubernetes namespace for Argo CD"
  type        = string
  default     = "argocd"
}

variable "chart_version" {
  description = "Argo CD Helm chart version"
  type        = string
  default     = "7.8.23"
}

variable "github_repo_url" {
  description = "GitHub repository URL registered in Argo CD"
  type        = string
}

variable "github_branch" {
  description = "Git revision that Argo CD syncs"
  type        = string
  default     = "main"
}

variable "django_app_path" {
  description = "Path to the django-app Helm chart inside the Git repository"
  type        = string
  default     = "charts/django-app"
}

variable "django_namespace" {
  description = "Destination namespace for the django-app Argo CD Application"
  type        = string
  default     = "django-app"
}

variable "ecr_repository_url" {
  description = "Amazon ECR repository URL passed to the django-app Helm chart"
  type        = string
}
