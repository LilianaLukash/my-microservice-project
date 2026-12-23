output "namespace" {
  description = "Kubernetes namespace where Argo CD is installed"
  value       = kubernetes_namespace.argocd.metadata[0].name
}

output "release_name" {
  description = "Helm release name of Argo CD"
  value       = helm_release.argocd.name
}

output "argocd_url_command" {
  description = "Command that prints the Argo CD LoadBalancer hostname"
  value       = "kubectl get svc argo-cd-argocd-server -n ${kubernetes_namespace.argocd.metadata[0].name} -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'"
}

output "argocd_admin_password_command" {
  description = "Command that prints the initial Argo CD admin password"
  value       = "kubectl -n ${kubernetes_namespace.argocd.metadata[0].name} get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
}
