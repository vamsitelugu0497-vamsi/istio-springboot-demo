#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
require_lab_context
require istioctl jq curl
kubectl get nodes -o wide
kubectl -n istio-demo get pods -L app,version
kubectl -n istio-demo get pods -o json | jq -e '
  (.items | length) == 11 and
  all(.items[]; ([.spec.containers[].name] | sort) == ["app", "istio-proxy"]) and
  all(.items[]; ([.status.containerStatuses[] | select(.ready == true)] | length) == 2)
'
kubectl -n istio-demo get service -o json | jq -e '(.items | length) == 10'
istioctl proxy-status
istioctl analyze -n istio-demo
echo "Mesh deployment checks passed. Now open a port-forward and run scripts/smoke-test.sh."
