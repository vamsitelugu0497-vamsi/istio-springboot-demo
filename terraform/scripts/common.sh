#!/usr/bin/env bash
# Shared functions; sourced by the EKS scripts.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
REGION=us-east-1
CLUSTER=istio-springboot-demo
CONTEXT=istio-springboot-demo-eks
PROJECT_TAG=istio-springboot-demo
RELEASE_TAG="${RELEASE_TAG:-demo-1}"
SERVICES=(customer-service catalog-service pricing-service inventory-service cart-service order-service payment-service shipping-service notification-service recommendation-service)
export AWS_PAGER=""
export AWS_REGION="$REGION"
export AWS_DEFAULT_REGION="$REGION"

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
require() { for tool in "$@"; do command -v "$tool" >/dev/null 2>&1 || die "Missing $tool"; done; }
awsr() { aws --region "$REGION" "$@"; }
validate_release() {
  [[ "$RELEASE_TAG" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,59}$ ]] ||
    die "RELEASE_TAG must be 1-60 letters, digits, dots, underscores or hyphens"
}
resolve_registry() {
  require aws
  ACCOUNT_ID="$(awsr sts get-caller-identity --query Account --output text)"
  [[ "$ACCOUNT_ID" =~ ^[0-9]{12}$ ]] || die "No valid AWS account ID returned"
  ECR_REGISTRY="$ACCOUNT_ID.dkr.ecr.$REGION.amazonaws.com"
}
repo_name() { printf '%s/%s\n' "$CLUSTER" "$1"; }
image_tag() { printf '%s-%s\n' "$1" "$RELEASE_TAG"; }
require_project_cluster() {
  local tag manager
  tag="$(awsr eks describe-cluster --name "$CLUSTER" --query 'cluster.tags.Project' --output text)"
  [[ "$tag" == "$PROJECT_TAG" ]] || die "Cluster has no matching Project tag; refusing to modify it"
  manager="$(awsr eks describe-cluster --name "$CLUSTER" --query cluster.tags.ManagedBy --output text)"
  [[ "$manager" == "terraform" ]] || die "Cluster is not managed by this Terraform project"
}
require_lab_context() {
  require aws kubectl
  require_project_cluster
  local context cluster_endpoint kube_endpoint
  context="$(kubectl config current-context)"
  [[ "$context" == "$CONTEXT" ]] || die "Expected context $CONTEXT, found $context"
  cluster_endpoint="$(awsr eks describe-cluster --name "$CLUSTER" --query cluster.endpoint --output text)"
  kube_endpoint="$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')"
  [[ "$cluster_endpoint" == "$kube_endpoint" ]] || die "Kubeconfig endpoint differs from the AWS cluster"
}
repo_is_ours() {
  local arn="$1" tag
  tag="$(awsr ecr list-tags-for-resource --resource-arn "$arn" --query "tags[?Key=='Project'].Value | [0]" --output text)"
  [[ "$tag" == "$PROJECT_TAG" ]]
}
