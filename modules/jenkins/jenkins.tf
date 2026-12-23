resource "kubernetes_namespace" "jenkins" {
  metadata {
    name = var.namespace
  }
}

resource "kubernetes_storage_class" "gp3" {
  metadata {
    name = var.storage_class
    annotations = {
      "storageclass.kubernetes.io/is-default-class" = "true"
    }
  }

  storage_provisioner    = "ebs.csi.aws.com"
  reclaim_policy         = "Delete"
  volume_binding_mode    = "WaitForFirstConsumer"
  allow_volume_expansion = true

  parameters = {
    type   = "gp3"
    fsType = "ext4"
  }
}

resource "helm_release" "jenkins" {
  name       = "jenkins"
  repository = "https://charts.jenkins.io"
  chart      = "jenkins"
  version    = var.chart_version
  namespace  = kubernetes_namespace.jenkins.metadata[0].name
  timeout    = 900

  values = [
    templatefile("${path.module}/values.yaml", {
      admin_user         = var.jenkins_admin_user
      admin_password     = var.jenkins_admin_password
      ecr_repository_url = var.ecr_repository_url
      github_repo_url    = var.github_repo_url
      github_branch      = var.github_branch
      storage_class      = var.storage_class
      jenkins_namespace  = var.namespace
    })
  ]

  depends_on = [
    kubernetes_namespace.jenkins,
    kubernetes_storage_class.gp3
  ]
}
