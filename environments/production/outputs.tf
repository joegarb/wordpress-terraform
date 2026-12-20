output "site_url" {
  description = "URL of the WordPress site"
  value       = module.environment.site_url
}

output "cloudfront_distribution_id" {
  description = "ID of the CloudFront distribution, e.g. for cache invalidations"
  value       = module.environment.cloudfront_distribution_id
}

output "alb_dns_name" {
  description = "DNS name of the application load balancer"
  value       = module.environment.alb_dns_name
}

output "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  value       = module.environment.ecs_cluster_name
}

output "ecs_service_name" {
  description = "Name of the ECS service running WordPress"
  value       = module.environment.ecs_service_name
}

output "db_endpoint" {
  description = "Writer endpoint of the Aurora cluster"
  value       = module.environment.db_endpoint
}

output "db_password" {
  description = "Database password for WordPress (generated when not supplied)"
  value       = module.environment.db_password
  sensitive   = true
}
