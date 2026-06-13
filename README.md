# aws-alb-cloudfront-eks

> Production ingress patterns for EKS: ALB Ingress Controller, CloudFront CDN, WAF, and path-based routing — fully automated with Terraform.

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

## Patterns covered

| Pattern | Use case |
|---------|----------|
| **ALB IngressGroup** | Share one ALB across multiple services (cost saving) |
| **CloudFront → ALB** | Global CDN + DDoS protection + edge caching |
| **WAF v2** | OWASP Top 10 protection, rate limiting, IP blocking |
| **Path-based routing** | `/api/*` → backend, `/*` → frontend on same ALB |
| **HTTPS redirect** | Force TLS, cert-manager for ACM certs |
| **Header-based routing** | Internal vs external traffic, canary by header |

## Architecture

```
Users (global)
      │
      ▼
┌─────────────────────────────────┐
│        CloudFront               │
│  - Edge cache (static assets)   │
│  - WAF (OWASP rules)            │
│  - SSL termination              │
│  Origins: ALB (dynamic)         │
│           S3 (static)           │
└────────────────┬────────────────┘
                 │ (dynamic requests only)
                 ▼
┌────────────────────────────────────────┐
│    AWS Application Load Balancer       │
│                                        │
│  /api/*     → api-service:80           │
│  /ws/*      → websocket-service:8080   │
│  /*         → frontend-service:3000    │
│                                        │
│  AWS WAF attached (rate limit + OWASP) │
└────────────────────────────────────────┘
         │              │             │
         ▼              ▼             ▼
   [api pods]    [ws pods]    [frontend pods]
     (EKS)         (EKS)        (EKS)
```

## Quick Start

```bash
# 1. Install AWS Load Balancer Controller
cd terraform/
terraform init
terraform apply -var="cluster_name=my-cluster" -var="domain=example.com"

# 2. Apply ingress configs
kubectl apply -f configs/ingress-group.yaml
kubectl apply -f configs/cloudfront-distribution.yaml  # Terraform resource
```

## IngressGroup — share one ALB

```yaml
# configs/ingress-group.yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: api-ingress
  namespace: production
  annotations:
    kubernetes.io/ingress.class: alb
    alb.ingress.kubernetes.io/group.name: production   # shared ALB
    alb.ingress.kubernetes.io/scheme: internet-facing
    alb.ingress.kubernetes.io/target-type: ip
    alb.ingress.kubernetes.io/listen-ports: '[{"HTTP":80},{"HTTPS":443}]'
    alb.ingress.kubernetes.io/ssl-redirect: "443"
    alb.ingress.kubernetes.io/wafv2-acl-arn: arn:aws:wafv2:...
spec:
  rules:
    - host: api.example.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: api-service
                port:
                  number: 80
```

## WAF rules included

- AWS Managed Rules: CommonRuleSet (OWASP Top 10)
- Rate limiting: 2000 requests/5min per IP
- Geo-blocking: configurable by country
- IP allowlist for admin paths (`/admin/*`)

## Terraform modules

```bash
terraform/
├── alb-controller.tf      # AWS LBC Helm + IRSA
├── cloudfront.tf          # Distribution + origin groups
├── waf.tf                 # WAFv2 ACL + rules
├── acm.tf                 # Certificate (DNS validated)
└── variables.tf
```

## License

MIT — by [Goutham Annem](https://linkedin.com/in/goutham-annem)
