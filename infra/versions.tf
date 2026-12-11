terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.80, < 7.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
    http = {
      source  = "hashicorp/http"
      version = "~> 3.4"
    }
  }

  # Backend S3 "partiel" : les valeurs (bucket, table de verrou...) sont dans
  # backend.hcl, généré par ops/scripts/00-bootstrap-backend.sh
  backend "s3" {}
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project = "shopops"
      Managed = "terraform"
    }
  }
}
