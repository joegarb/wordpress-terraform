module "acm" {
  source                    = "terraform-aws-modules/acm/aws"
  version                   = "~> 6.0"
  domain_name               = var.site_domain
  subject_alternative_names = [local.alb_domain]
  zone_id                   = data.aws_route53_zone.this.zone_id

  validation_method = "DNS"
  tags              = var.tags

  providers = {
    aws = aws.us_east_1 # cloudfront needs acm certificate to be from "us-east-1" region
  }
}

locals {
  # Static WordPress paths and how long CloudFront caches them, in seconds
  static_cache_ttls = {
    "wp-content/*"  = 900
    "wp-includes/*" = 3600
  }
}

data "aws_cloudfront_cache_policy" "disabled" {
  name = "Managed-CachingDisabled"
}

data "aws_cloudfront_origin_request_policy" "all_viewer" {
  name = "Managed-AllViewer"
}

resource "aws_cloudfront_cache_policy" "static" {
  for_each = local.static_cache_ttls

  name        = "${var.environment}-${trimsuffix(each.key, "/*")}"
  min_ttl     = each.value
  default_ttl = each.value
  max_ttl     = each.value

  parameters_in_cache_key_and_forwarded_to_origin {
    enable_accept_encoding_brotli = true
    enable_accept_encoding_gzip   = true

    headers_config {
      header_behavior = "whitelist"
      headers {
        items = ["Host"]
      }
    }

    cookies_config {
      cookie_behavior = "none"
    }

    query_strings_config {
      query_string_behavior = "all"
    }
  }
}

resource "aws_cloudfront_distribution" "this" {
  origin {
    domain_name = local.alb_domain
    origin_id   = "alb"

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  enabled         = true
  is_ipv6_enabled = true
  comment         = var.site_domain

  aliases = [var.site_domain]

  # Pages are dynamic, so pass everything through uncached
  default_cache_behavior {
    allowed_methods          = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods           = ["GET", "HEAD", "OPTIONS"]
    target_origin_id         = "alb"
    cache_policy_id          = data.aws_cloudfront_cache_policy.disabled.id
    origin_request_policy_id = data.aws_cloudfront_origin_request_policy.all_viewer.id
    viewer_protocol_policy   = "redirect-to-https"
    compress                 = true
  }

  dynamic "ordered_cache_behavior" {
    for_each = local.static_cache_ttls
    content {
      path_pattern           = ordered_cache_behavior.key
      allowed_methods        = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
      cached_methods         = ["GET", "HEAD", "OPTIONS"]
      target_origin_id       = "alb"
      cache_policy_id        = aws_cloudfront_cache_policy.static[ordered_cache_behavior.key].id
      viewer_protocol_policy = "redirect-to-https"
      compress               = true
    }
  }

  price_class = "PriceClass_100"
  tags        = var.tags
  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    acm_certificate_arn      = module.acm.acm_certificate_arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }

  # CloudFront caches errors for five minutes by default; keep it short so a broken deploy recovers quickly.
  dynamic "custom_error_response" {
    for_each = [400, 403, 404, 405]
    content {
      error_code            = custom_error_response.value
      error_caching_min_ttl = 30
    }
  }

  depends_on = [
    aws_ecs_service.this
  ]
}
