terraform {
  # 1.10+ for S3 native state locking (use_lockfile)
  required_version = ">= 1.10"

  # bucket and region come from backend.hcl; see the root README
  backend "s3" {
    key          = "production/terraform.tfstate"
    use_lockfile = true
    encrypt      = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
