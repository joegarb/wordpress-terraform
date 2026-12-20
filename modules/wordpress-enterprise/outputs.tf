output "site_url" {
  description = "URL of the WordPress site"
  value       = "https://${var.site_domain}"
}

output "cloudfront_distribution_id" {
  description = "ID of the CloudFront distribution, e.g. for cache invalidations"
  value       = aws_cloudfront_distribution.this.id
}

output "alb_dns_name" {
  description = "DNS name of the application load balancer"
  value       = module.alb.this_lb_dns_name
}

output "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  value       = aws_ecs_cluster.this.name
}

output "ecs_service_name" {
  description = "Name of the ECS service running WordPress"
  value       = aws_ecs_service.this.name
}

output "db_endpoint" {
  description = "Writer endpoint of the Aurora cluster"
  value       = aws_rds_cluster.this.endpoint
}

output "db_password" {
  description = "Database password for WordPress (generated when not supplied via var.db_password)"
  value       = var.db_password != null ? var.db_password : random_password.db_password.result
  sensitive   = true
}
