mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = { names = ["us-east-1a", "us-east-1b", "us-east-1c"] }
  }
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
}

mock_provider "aws" {
  alias = "us_east_1"
}

mock_provider "random" {}

variables {
  environment = "test"
  site_domain = "www.example.com"
}

run "alb_domain_defaults_to_origin_subdomain" {
  command = plan

  assert {
    condition     = aws_route53_record.wordpress.name == "origin.www.example.com"
    error_message = "alb_domain should default to origin.<site_domain>"
  }
}

run "hosted_zone_defaults_to_apex_domain" {
  command = plan

  assert {
    condition     = data.aws_route53_zone.this.name == "example.com"
    error_message = "hosted zone should default to the apex of site_domain"
  }
}

run "alb_only_reachable_from_cloudfront_by_default" {
  command = plan

  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.alb_https_public) == 0
    error_message = "the ALB should not accept public traffic unless enable_direct_alb_access is set"
  }
}

run "direct_alb_access_opens_https" {
  command = plan

  variables {
    enable_direct_alb_access = true
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.alb_https_public[0].cidr_ipv4 == "0.0.0.0/0"
    error_message = "enable_direct_alb_access should open HTTPS to the internet"
  }
}

run "rejects_invalid_site_domain" {
  command = plan

  variables {
    site_domain = "not a domain"
  }

  expect_failures = [var.site_domain]
}
