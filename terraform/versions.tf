terraform {
  required_version = ">= 1.10.0, < 2.0.0"

  # Partial configuration: bucket, region and profile come from
  # backend.s3.tfbackend (see backend.s3.tfbackend.example).
  backend "s3" {
    key          = "cam-storage-ftp/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75.0"
    }
  }
}

provider "aws" {
  region  = var.region
  profile = var.aws_profile

  default_tags {
    tags = { Project = var.name }
  }
}
