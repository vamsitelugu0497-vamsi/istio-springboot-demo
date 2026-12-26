#!/usr/bin/env bash
# Print deployment YAML using ECR image URLs. No resources are modified.
set -euo pipefail
source "$(dirname "$0")/common.sh"
validate_release
if [[ -z "${ECR_REGISTRY:-}" ]]; then resolve_registry; fi
[[ "$ECR_REGISTRY" =~ ^[0-9]{12}\.dkr\.ecr\.us-east-1\.amazonaws\.com$ ]] ||
  die "Expected a us-east-1 ECR registry URI"
# Preserve the original 10 Services, 11 Deployments, labels, ports and all probes.
sed -E "s|^([[:space:]]*image: )istio-demo/([a-z0-9-]+):(v[12])$|\1$ECR_REGISTRY/$CLUSTER/\2:\3-$RELEASE_TAG|" \
  "$ROOT/k8s/10-services.yaml"
