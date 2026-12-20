module "environment" {
  source = "../../modules/wordpress-enterprise"

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  environment       = var.environment
  site_domain       = var.site_domain
  public_alb_domain = var.public_alb_domain
}
