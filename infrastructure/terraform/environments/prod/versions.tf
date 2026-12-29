terraform {
  required_version = ">= 1.11.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
    }
  }

  # scripts/setup-aws.ps1 creates the bucket. S3 itself locks the state, so no DynamoDB table is needed.
  backend "s3" {
    key          = "prod/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "us-east-1"

  # Every resource can be found and priced by these tags.
  default_tags {
    tags = {
      Project     = "cloudops-hub"
      Environment = "prod"
      ManagedBy   = "terraform"
    }
  }
}
