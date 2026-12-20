module "vpc" {
  source                 = "terraform-aws-modules/vpc/aws"
  name                   = var.environment
  cidr                   = "10.0.0.0/16"
  azs                    = slice(data.aws_availability_zones.this.names, 0, 3)
  private_subnets        = ["10.0.100.0/24", "10.0.101.0/24", "10.0.102.0/24"]
  public_subnets         = ["10.0.0.0/24", "10.0.1.0/24", "10.0.2.0/24"]
  enable_nat_gateway     = true
  single_nat_gateway     = !var.enable_ha_nat
  one_nat_gateway_per_az = var.enable_ha_nat
  tags                   = var.tags
  version                = "~> 6.0"
  enable_dns_hostnames   = true
}
