#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "$(kubectl config current-context)" != "kind-istio-demo" ]]; then
  echo 'Refusing to deploy outside kind-istio-demo' >&2
  exit 1
fi
kubectl apply -f k8s/00-namespace.yaml
kubectl apply -f k8s/10-services.yaml
kubectl apply -f istio/base/20-pricing-subsets.yaml
kubectl apply -f istio/base/30-pricing-stable.yaml
kubectl apply -f istio/base/10-ingress.yaml
kubectl apply -f istio/base/40-access-logs.yaml
kubectl -n istio-demo wait --for=condition=Available deployment --all --timeout=600s
kubectl -n istio-demo get pods,svc
istioctl analyze -n istio-demo
