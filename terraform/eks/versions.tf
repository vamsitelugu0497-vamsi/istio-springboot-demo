terraform {
  required_version = ">= 1.14.3, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "= 6.75.0"
    }
  }
}

provider "aws" {
  region = local.region

  default_tags {
    tags = {
      Project     = local.cluster_name
      Environment = "learning"
      ManagedBy   = "terraform"
    }
  }
}
