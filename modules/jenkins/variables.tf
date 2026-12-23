variable "namespace" {
  description = "Kubernetes namespace for Jenkins"
  type        = string
  default     = "jenkins"
}

variable "chart_version" {
  description = "Jenkins Helm chart version"
  type        = string
  default     = "5.8.127"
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
}

variable "ecr_repository_url" {
  description = "Amazon ECR repository URL used by the Jenkins pipeline"
  type        = string
}

variable "github_repo_url" {
  description = "GitHub repository URL for the Jenkins pipeline job"
  type        = string
}

variable "github_branch" {
  description = "Git branch that the Jenkins pipeline job tracks"
  type        = string
  default     = "lesson-8-9"
}

variable "storage_class" {
  description = "StorageClass used by the Jenkins persistent volume"
  type        = string
  default     = "gp3"
}
