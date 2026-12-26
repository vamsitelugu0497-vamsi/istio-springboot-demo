output "istio_version" {
  value = local.istio_version
}

output "application_namespace" {
  value = kubernetes_namespace_v1.application.metadata[0].name
}

output "port_forward_command" {
  value = "kubectl -n istio-system port-forward svc/istio-ingressgateway 8088:80"
}
