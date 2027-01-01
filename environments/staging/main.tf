locals {
  # Named after the workspace, so extra staging environments (see README) don't collide
  environment = coalesce(var.environment, terraform.workspace == "default" ? "staging" : terraform.workspace)
}

module "environment" {
  source  = "joegarb/wordpress-ec2/aws"
  version = "1.0.0"

  site_domain             = var.site_domain
  hosted_zone_name        = var.hosted_zone_name
  enable_public_ssh       = var.enable_public_ssh
  letsencrypt_email       = var.letsencrypt_email
  environment             = local.environment
  tags                    = var.tags
  instance_type           = var.instance_type
  key_name                = var.key_name
  image                   = var.image
  db_username             = var.db_username
  db_password             = var.db_password
  wp_debug                = var.wp_debug
  wp_debug_log            = var.wp_debug_log
  wp_extra                = var.wp_extra
  scheduled_stop_enabled  = var.scheduled_stop_enabled
  scheduled_stop_timezone = var.scheduled_stop_timezone
  scheduled_start         = var.scheduled_start
  scheduled_stop          = var.scheduled_stop
  sftp_username           = var.sftp_username
  sftp_password           = var.sftp_password
}
