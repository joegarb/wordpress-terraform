module "environment" {
  source  = "joegarb/wordpress-fargate/aws"
  version = "1.0.0"

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  environment              = var.environment
  site_domain              = var.site_domain
  hosted_zone_name         = var.hosted_zone_name
  alb_domain               = var.alb_domain
  enable_direct_alb_access = var.enable_direct_alb_access
  enable_ha_nat            = var.enable_ha_nat
  deletion_protection      = var.deletion_protection
  tags                     = var.tags
  image                    = var.image
  task_cpu                 = var.task_cpu
  task_memory              = var.task_memory
  min_tasks                = var.min_tasks
  max_tasks                = var.max_tasks
  db_username              = var.db_username
  db_password              = var.db_password
  db_min_capacity          = var.db_min_capacity
  db_max_capacity          = var.db_max_capacity
  wp_debug                 = var.wp_debug
  wp_debug_log             = var.wp_debug_log
  wp_extra                 = var.wp_extra
}
