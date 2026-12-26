#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
require aws kubectl
validate_release
resolve_registry
require_lab_context
cd "$ROOT"

[[ "$(kubectl -n istio-system get svc istio-ingressgateway -o jsonpath='{.spec.type}')" == "ClusterIP" ]] ||
  die "Istio gateway not configured as expected. Apply terraform/istio first."
[[ "$(kubectl get ns istio-demo -o jsonpath='{.metadata.labels.istio-injection}')" == "enabled" ]] ||
  die "Application namespace not configured. Apply terraform/istio first."

for service in "${SERVICES[@]}"; do
  awsr ecr describe-images --repository-name "$(repo_name "$service")" \
    --image-ids "imageTag=$(image_tag v1)" >/dev/null
done
awsr ecr describe-images --repository-name "$(repo_name pricing-service)" \
  --image-ids "imageTag=$(image_tag v2)" >/dev/null

manifest="$(mktemp "${TMPDIR:-/tmp}/istio-tf-workloads.XXXXXX")"
trap 'rm -f "$manifest"' EXIT
ECR_REGISTRY="$ECR_REGISTRY" bash terraform/scripts/render-manifests.sh > "$manifest"
[[ "$(grep -c 'image: .*\.dkr\.ecr\.' "$manifest")" -eq 11 ]] || die "Expected 11 ECR container images"
kubectl apply --dry-run=server -f "$manifest" >/dev/null
kubectl apply -f "$manifest"
kubectl apply -f istio/base/20-pricing-subsets.yaml
kubectl apply -f istio/base/30-pricing-stable.yaml
kubectl apply -f istio/base/10-ingress.yaml
kubectl apply -f istio/base/40-access-logs.yaml
kubectl -n istio-demo get deployment -o name | while IFS= read -r deployment; do
  kubectl -n istio-demo rollout status "$deployment" --timeout=600s
done
kubectl -n istio-demo get deployments,svc,pods
