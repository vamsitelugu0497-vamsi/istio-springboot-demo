locals {
  region        = "us-east-1"
  cluster_name  = "istio-springboot-demo"
  istio_version = "1.32.2"
  istio_repo    = "https://blob.istio.io/istio-release/charts"
}

resource "kubernetes_namespace_v1" "istio_system" {
  metadata {
    name = "istio-system"
  }
}

resource "helm_release" "istio_base" {
  name       = "istio-base"
  repository = local.istio_repo
  chart      = "base"
  version    = local.istio_version
  namespace  = kubernetes_namespace_v1.istio_system.metadata[0].name
  wait       = true
  timeout    = 600

  values = [yamlencode({
    defaultRevision = "default"
  })]
}

resource "helm_release" "istiod" {
  name       = "istiod"
  repository = local.istio_repo
  chart      = "istiod"
  version    = local.istio_version
  namespace  = kubernetes_namespace_v1.istio_system.metadata[0].name
  wait       = true
  timeout    = 600

  values = [file("${path.module}/istiod-values.yaml")]

  depends_on = [helm_release.istio_base]
}

resource "helm_release" "gateway" {
  name       = "istio-ingressgateway"
  repository = local.istio_repo
  chart      = "gateway"
  version    = local.istio_version
  namespace  = kubernetes_namespace_v1.istio_system.metadata[0].name
  wait       = true
  timeout    = 600

  values = [file("${path.module}/gateway-values.yaml")]

  depends_on = [helm_release.istiod]
}

# Label the application namespace before any Spring Boot Pods are created.
resource "kubernetes_namespace_v1" "application" {
  metadata {
    name = "istio-demo"
    labels = {
      "istio-injection" = "enabled"
    }
  }
  depends_on = [helm_release.gateway]
}
