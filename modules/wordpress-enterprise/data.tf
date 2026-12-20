data "aws_region" "this" {}
data "aws_availability_zones" "this" {}
data "aws_route53_zone" "this" {
  # Use an explicit hosted_zone_name when set (e.g. a delegated subdomain zone), otherwise
  # derive the apex from site_domain e.g. "foo.example.com" => "example.com".
  name = coalesce(var.hosted_zone_name, replace(var.site_domain, "/.*\\b(\\w+\\.\\w+)\\.?$/", "$1"))
}

locals {
  alb_domain = coalesce(var.alb_domain, "origin.${var.site_domain}")
}
