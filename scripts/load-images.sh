#!/usr/bin/env bash
set -euo pipefail
services=(customer catalog pricing inventory cart order payment shipping notification recommendation)
images=()
for service in "${services[@]}"; do
  images+=("istio-demo/${service}-service:v1")
done
images+=(istio-demo/pricing-service:v2)
kind load docker-image "${images[@]}" --name istio-demo
