terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "aws-practice"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

locals {
  ec2_effective_ami_id = var.ec2_ami_id != "" ? var.ec2_ami_id : data.aws_ami.amazon_linux_2023.id
}

# ─────────────────────────────────────────────
# EC2 Module
# ─────────────────────────────────────────────
module "ec2" {
  source = "./modules/ec2"

  project_name                   = var.project_name
  environment                    = var.environment
  instance_type                  = var.ec2_instance_type
  ami_id                         = local.ec2_effective_ami_id
  key_pair_name                  = var.key_pair_name
  my_ip_cidr                     = var.my_ip_cidr
  existing_instance_profile_name = var.ec2_existing_instance_profile_name
}

# ─────────────────────────────────────────────
# S3 Module
# ─────────────────────────────────────────────
module "s3" {
  source = "./modules/s3"

  project_name = var.project_name
  environment  = var.environment
}

# ─────────────────────────────────────────────
# Lambda Module
# ─────────────────────────────────────────────
module "lambda" {
  source = "./modules/lambda"

  project_name       = var.project_name
  environment        = var.environment
  s3_bucket_name     = module.s3.bucket_name
  s3_bucket_arn      = module.s3.bucket_arn
  existing_role_name = var.lambda_existing_role_name
}
