output "namespace" {
  description = "Kubernetes namespace where Jenkins is installed"
  value       = kubernetes_namespace.jenkins.metadata[0].name
}

output "release_name" {
  description = "Helm release name of Jenkins"
  value       = helm_release.jenkins.name
}

output "jenkins_url_command" {
  description = "Command that prints the Jenkins LoadBalancer hostname"
  value       = "kubectl get svc jenkins -n ${kubernetes_namespace.jenkins.metadata[0].name} -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'"
}

output "jenkins_admin_password_command" {
  description = "Command that prints the Jenkins administrator password"
  value       = "kubectl get secret jenkins -n ${kubernetes_namespace.jenkins.metadata[0].name} -o jsonpath='{.data.jenkins-admin-password}' | base64 -d"
}
