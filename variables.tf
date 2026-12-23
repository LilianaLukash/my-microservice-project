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
