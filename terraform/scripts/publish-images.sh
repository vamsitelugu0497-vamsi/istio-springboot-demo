#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
require aws docker mvn java
validate_release
resolve_registry
cd "$ROOT"
docker info >/dev/null
docker buildx version
# Stage 1: compile, run tests and package the ten Spring Boot applications.
mvn -B -ntp clean verify
# Stage 2: log Docker into the account's private ECR registry.
awsr ecr get-login-password | docker login --username AWS --password-stdin "$ECR_REGISTRY"

publish_one() {
  local service="$1" version="$2" repo tag arn target
  repo="$(repo_name "$service")"
  tag="$(image_tag "$version")"
  arn="$(awsr ecr describe-repositories --repository-names "$repo" --query 'repositories[0].repositoryArn' --output text 2>/dev/null || true)"
  if [[ -z "$arn" || "$arn" == "None" ]]; then
    arn="$(awsr ecr create-repository --repository-name "$repo" \
      --image-tag-mutability IMMUTABLE \
      --image-scanning-configuration scanOnPush=true \
      --encryption-configuration encryptionType=AES256 \
      --tags "Key=Project,Value=$PROJECT_TAG" \
      --query repository.repositoryArn --output text)"
  fi
  repo_is_ours "$arn" || die "Repository $repo is not tagged for this project"
  target="$ECR_REGISTRY/$repo:$tag"
  if awsr ecr describe-images --repository-name "$repo" --image-ids "imageTag=$tag" >/dev/null 2>&1; then
    echo "Already published (immutable tag): $target"
    return
  fi
  # Mac M2 builds arm64 by default. These EKS nodes are x86_64, so select amd64.
  docker buildx build --platform linux/amd64 --provenance=false --sbom=false \
    --tag "$target" --push "$service"
  awsr ecr describe-images --repository-name "$repo" --image-ids "imageTag=$tag" \
    --query 'imageDetails[0].imageDigest' --output text
}
for service in "${SERVICES[@]}"; do
  publish_one "$service" v1
done
# Same code and image behavior switch via SERVICE_VERSION=v2 in the Deployment.
publish_one pricing-service v2
echo "Published 11 image tags across 10 ECR repositories. Release: $RELEASE_TAG"
