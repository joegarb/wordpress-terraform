mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
}

mock_provider "cloudinit" {}
mock_provider "random" {}

variables {
  environment = "test"
  site_domain = "staging.example.com"
}

run "no_public_ssh_by_default" {
  command = plan

  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.ssh_public_ipv4) == 0 && length(aws_vpc_security_group_ingress_rule.ssh_public_ipv6) == 0
    error_message = "SSH should not be open unless enable_public_ssh is set"
  }
}

run "public_ssh_can_be_enabled" {
  command = plan

  variables {
    enable_public_ssh = true
  }

  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.ssh_public_ipv4) == 1 && length(aws_vpc_security_group_ingress_rule.ssh_public_ipv6) == 1
    error_message = "enable_public_ssh should open SSH over IPv4 and IPv6"
  }
}

run "hosted_zone_defaults_to_apex_domain" {
  command = plan

  assert {
    condition     = data.aws_route53_zone.this.name == "example.com"
    error_message = "hosted zone should default to the apex of site_domain"
  }
}

run "site_is_http_without_letsencrypt_email" {
  command = plan

  assert {
    condition     = output.site_url == "http://staging.example.com"
    error_message = "without letsencrypt_email the site should be served over HTTP"
  }
}

run "site_is_https_with_letsencrypt_email" {
  command = plan

  variables {
    letsencrypt_email = "you@example.com"
  }

  assert {
    condition     = output.site_url == "https://staging.example.com"
    error_message = "letsencrypt_email should switch the site to HTTPS"
  }
}

run "rejects_invalid_letsencrypt_email" {
  command = plan

  variables {
    letsencrypt_email = "not-an-email"
  }

  expect_failures = [var.letsencrypt_email]
}
