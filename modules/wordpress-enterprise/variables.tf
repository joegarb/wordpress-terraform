variable "environment" {
  description = "Environment name which will be prefixed on all the resources to be created"
  type        = string
}

variable "site_domain" {
  description = "The primary domain name of the website"
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$", var.site_domain))
    error_message = "site_domain must be a valid domain name, e.g. \"example.com\" or \"cloud.example.com\"."
  }
}

variable "hosted_zone_name" {
  description = "Name of the existing Route 53 hosted zone that serves DNS for site_domain. Defaults to the apex/registered domain derived from site_domain (e.g. \"cloud.example.com\" => \"example.com\"). Set this to site_domain itself when you delegate the subdomain to its own hosted zone."
  type        = string
  default     = null
}

variable "alb_domain" {
  description = "Domain name for the load balancer, which CloudFront uses as its origin. Must be in the same hosted zone as site_domain. Defaults to \"origin.<site_domain>\"."
  type        = string
  default     = null
}

variable "enable_direct_alb_access" {
  description = "When true, the load balancer accepts HTTPS from the internet at alb_domain, e.g. to debug around CloudFront. Defaults to false so only CloudFront can reach it."
  type        = bool
  default     = false
}

variable "enable_ha_nat" {
  description = "When true, runs one NAT gateway per availability zone so outbound traffic survives an AZ outage. Defaults to false: a single NAT gateway, at about a third of the cost."
  type        = bool
  default     = false
}

variable "deletion_protection" {
  description = "Whether to protect the database and load balancer from deletion. To tear down, apply with this set to false first, then run terraform destroy."
  type        = bool
  default     = true
}

variable "tags" {
  description = "AWS Tags to add to all resources created (where possible); see https://aws.amazon.com/answers/account-management/aws-tagging-strategies/"
  type        = map(any)
  default     = {}
}

variable "image" {
  description = "Docker image for WordPress. Must support arm64, as the tasks run on Graviton."
  type        = string
  default     = "wordpress"
}

variable "task_cpu" {
  description = "CPU units for each WordPress task (1024 = 1 vCPU)"
  type        = number
  default     = 1024
}

variable "task_memory" {
  description = "Memory in MiB for each WordPress task"
  type        = number
  default     = 2048
}

variable "min_tasks" {
  description = "Minimum number of WordPress tasks to keep running"
  type        = number
  default     = 1
}

variable "max_tasks" {
  description = "Maximum number of WordPress tasks to scale out to under CPU load"
  type        = number
  default     = 2
}

variable "db_username" {
  description = "Database username for WordPress"
  type        = string
  default     = "wordpress"
}

variable "db_password" {
  description = "Database password for WordPress"
  type        = string
  default     = null
  sensitive   = true
}

variable "db_min_capacity" {
  description = "Minimum Aurora Serverless v2 capacity in ACUs; see https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/aurora-serverless-v2.how-it-works.html"
  type        = number
  default     = 1
}

variable "db_max_capacity" {
  description = "Maximum Aurora Serverless v2 capacity in ACUs"
  type        = number
  default     = 2
}

variable "wp_debug" {
  description = "Whether to enable WordPress debugging"
  type        = number
  default     = 0
}

variable "wp_debug_log" {
  description = "Whether to write WordPress debug logs to CloudWatch. Requires wp_debug to also be set."
  type        = bool
  default     = true
}

variable "wp_extra" {
  description = "Extra config to go into wp-config.php"
  type        = string
  default     = ""
}
