locals {
  alb_domain = coalesce(var.alb_domain, "origin.${var.site_domain}")
}

module "acm_alb" {
  source  = "terraform-aws-modules/acm/aws"
  version = "~> 6.0"
  # CloudFront forwards the viewer's Host header, so it checks the origin certificate against site_domain.
  # Same names as the CloudFront certificate, so it reuses that one's DNS validation records.
  domain_name               = var.site_domain
  subject_alternative_names = [local.alb_domain]
  zone_id                   = data.aws_route53_zone.this.zone_id

  validation_method       = "DNS"
  create_route53_records  = false
  validation_record_fqdns = module.acm.validation_route53_record_fqdns
  tags                    = var.tags
}

data "aws_ec2_managed_prefix_list" "cloudfront" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

resource "aws_security_group" "alb" {
  name        = "${var.environment}-alb"
  description = "WordPress load balancer"
  vpc_id      = module.vpc.vpc_id
  tags        = var.tags
}

resource "aws_vpc_security_group_ingress_rule" "alb_https_from_cloudfront" {
  security_group_id = aws_security_group.alb.id
  description       = "HTTPS from CloudFront"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  prefix_list_id    = data.aws_ec2_managed_prefix_list.cloudfront.id
}

resource "aws_vpc_security_group_ingress_rule" "alb_https_public" {
  count             = var.enable_direct_alb_access ? 1 : 0
  security_group_id = aws_security_group.alb.id
  description       = "HTTPS from anywhere (direct access)"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "alb_to_wordpress" {
  security_group_id            = aws_security_group.alb.id
  description                  = "HTTP to WordPress tasks"
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.wordpress.id
}

module "alb" {
  source  = "terraform-aws-modules/alb/aws"
  version = "~> 10.0"

  name                       = var.environment
  load_balancer_type         = "application"
  vpc_id                     = module.vpc.vpc_id
  subnets                    = module.vpc.public_subnets
  create_security_group      = false
  security_groups            = [aws_security_group.alb.id]
  enable_deletion_protection = var.deletion_protection

  listeners = {
    https = {
      port            = 443
      protocol        = "HTTPS"
      certificate_arn = module.acm_alb.acm_certificate_arn
      # TLS 1.2 as well as 1.3, because CloudFront connects to origins over TLS 1.2
      ssl_policy = "ELBSecurityPolicy-TLS13-1-2-2021-06"

      fixed_response = {
        content_type = "text/plain"
        status_code  = "404"
      }

      rules = {
        wordpress = {
          priority = 100
          actions  = [{ forward = { target_group_key = "wordpress" } }]
          conditions = [{
            host_header = { values = [var.site_domain, local.alb_domain] }
          }]
        }
      }
    }
  }

  target_groups = {
    wordpress = {
      name              = var.environment
      protocol          = "HTTP"
      port              = 80
      target_type       = "ip"
      create_attachment = false # ECS registers task IPs itself

      health_check = {
        path    = "/"
        matcher = "200,301,302"
      }
    }
  }

  tags = var.tags
}
