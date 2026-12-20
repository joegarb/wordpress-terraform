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

resource "aws_security_group" "alb" {
  name        = "${var.environment}-alb"
  description = "Allow HTTPS inbound traffc"
  vpc_id      = module.vpc.vpc_id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port = 0
    to_port   = 0
    protocol  = "-1"
    self      = true
  }

  tags = var.tags
}

module "alb" {
  source  = "terraform-aws-modules/alb/aws"
  version = "~> 10.0"

  name                  = var.environment
  load_balancer_type    = "application"
  vpc_id                = module.vpc.vpc_id
  subnets               = module.vpc.public_subnets
  create_security_group = false
  security_groups       = [aws_security_group.alb.id]
  # This is a disposable reference stack; turn on for a real production site
  enable_deletion_protection = false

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
