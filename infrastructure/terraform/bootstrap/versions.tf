terraform {
  required_version = ">= 1.15.0" # the first version whose S3 storage accepts "aws login"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  # scripts/setup-aws.ps1 creates the bucket and passes its name.
  backend "s3" {
    key          = "bootstrap/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Project     = "cloudops-hub"
      Environment = "shared"
      ManagedBy   = "terraform"
    }
  }
}
