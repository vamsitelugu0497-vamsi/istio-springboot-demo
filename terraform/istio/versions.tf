terraform {
  required_version = ">= 1.14.3, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "= 6.75.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "= 3.3.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "= 3.6.0"
    }
  }
}

provider "aws" {
  region = local.region
}

data "aws_eks_cluster" "lab" {
  name = local.cluster_name

  lifecycle {
    postcondition {
      condition     = lookup(self.tags, "Project", "") == local.cluster_name && lookup(self.tags, "ManagedBy", "") == "terraform"
      error_message = "Refusing to configure a cluster not created by this Terraform learning project."
    }
  }
}

# The AWS CLI fetches fresh, short-lived EKS auth tokens; use the same AWS
# identity/profile that created the cluster. No Kubernetes token in state.
provider "helm" {
  kubernetes = {
    host                   = data.aws_eks_cluster.lab.endpoint
    cluster_ca_certificate = base64decode(data.aws_eks_cluster.lab.certificate_authority[0].data)
    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", local.cluster_name, "--region", local.region]
    }
  }
}

provider "kubernetes" {
  host                   = data.aws_eks_cluster.lab.endpoint
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.lab.certificate_authority[0].data)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", local.cluster_name, "--region", local.region]
  }
}
