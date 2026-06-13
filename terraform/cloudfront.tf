resource "aws_cloudfront_distribution" "eks_frontend" {
  enabled             = true
  is_ipv6_enabled     = true
  comment             = "${var.cluster_name} — EKS frontend via ALB"
  default_root_object = "index.html"
  price_class         = "PriceClass_100"  # US/EU only for cost savings

  # ALB origin (dynamic requests)
  origin {
    domain_name = var.alb_dns_name
    origin_id   = "alb-origin"

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }

    custom_header {
      name  = "X-Origin-Verify"
      value = var.cloudfront_origin_secret  # WAF rule blocks requests missing this header
    }
  }

  # S3 origin (static assets)
  origin {
    domain_name            = aws_s3_bucket.static_assets.bucket_regional_domain_name
    origin_id              = "s3-static"
    origin_access_control_id = aws_cloudfront_origin_access_control.s3.id
  }

  # Static assets cache behavior (high TTL)
  ordered_cache_behavior {
    path_pattern     = "/static/*"
    target_origin_id = "s3-static"
    allowed_methods  = ["GET", "HEAD", "OPTIONS"]
    cached_methods   = ["GET", "HEAD"]

    forwarded_values {
      query_string = false
      cookies { forward = "none" }
    }

    min_ttl     = 86400
    default_ttl = 604800   # 7 days
    max_ttl     = 31536000 # 1 year
    compress    = true
    viewer_protocol_policy = "redirect-to-https"
  }

  # Default behavior — ALB (dynamic)
  default_cache_behavior {
    target_origin_id       = "alb-origin"
    allowed_methods        = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods         = ["GET", "HEAD"]
    viewer_protocol_policy = "redirect-to-https"
    compress               = true

    forwarded_values {
      query_string = true
      headers      = ["Authorization", "Host", "Origin", "X-Forwarded-For"]
      cookies { forward = "all" }
    }

    min_ttl     = 0
    default_ttl = 0    # no caching for dynamic content by default
    max_ttl     = 0
  }

  web_acl_id = aws_wafv2_web_acl.cloudfront.arn

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    acm_certificate_arn      = var.acm_certificate_arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }

  tags = {
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}
