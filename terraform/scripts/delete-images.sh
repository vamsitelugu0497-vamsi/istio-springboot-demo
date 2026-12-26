#!/usr/bin/env bash
# Optional, destructive ECR cleanup; the repositories are not managed by Terraform.
set -euo pipefail
source "$(dirname "$0")/common.sh"
require aws
resolve_registry

echo "This permanently removes only the project's ten tagged ECR repositories and their images."
read -r -p "Type DELETE-ECR to confirm: " answer
[[ "$answer" == "DELETE-ECR" ]] || die "Cancelled"

for service in "${SERVICES[@]}"; do
  repo="$(repo_name "$service")"
  if ! arn="$(awsr ecr describe-repositories --repository-names "$repo" --query 'repositories[0].repositoryArn' --output text 2>&1)"; then
    if [[ "$arn" == *RepositoryNotFoundException* ]]; then echo "Already absent: $repo"; continue; fi
    die "$arn"
  fi
  [[ "$arn" != "None" && -n "$arn" ]] || die "No ARN returned for $repo"
  repo_is_ours "$arn" || die "Refusing to delete untagged or unrelated repository: $repo"
  awsr ecr delete-repository --repository-name "$repo" --force --query repository.repositoryName --output text
done
