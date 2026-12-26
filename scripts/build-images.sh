#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mvn -B -ntp clean verify
services=(customer catalog pricing inventory cart order payment shipping notification recommendation)
for service in "${services[@]}"; do
  docker build -t "istio-demo/${service}-service:v1" "${service}-service"
done
# Same binary, separate image tag; SERVICE_VERSION=v2 enables the new pricing behavior.
docker tag istio-demo/pricing-service:v1 istio-demo/pricing-service:v2
