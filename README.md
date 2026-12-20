# WordPress on AWS

Modular Terraform for running a WordPress site on AWS, with separate production and staging environments on different infrastructure tiers.

## Environments

Production and staging use different infrastructure tiers to save cost. The tradeoff is that staging isn't a faithful copy of production.

- **Production — [`wordpress-enterprise`](modules/wordpress-enterprise)**: a highly-available, containerized stack (diagram below).
- **Staging — [`wordpress-all-in-one`](modules/wordpress-all-in-one)**: a single EC2 instance running WordPress via docker-compose, with scheduled stop/start to save money while idle.

## Production architecture

```mermaid
flowchart TB
    user((User)) --> cf[CloudFront CDN]
    subgraph VPC
      alb[Application Load Balancer] --> ecs[ECS Fargate<br/>WordPress · autoscaled]
      ecs --> efs[(EFS<br/>shared WordPress files)]
      ecs --> db[(Aurora Serverless v2<br/>MySQL 8.4)]
    end
    cf --> alb
    r53[Route 53] -. DNS .-> cf
    cw[CloudWatch] -. logs · alarms · autoscaling .-> ecs
```

## Repository layout

| Path | What |
|---|---|
| `environments/production` | Production root module (uses `wordpress-enterprise`) |
| `environments/staging/staging1` | Staging root module (uses `wordpress-all-in-one`) |
| `modules/wordpress-enterprise` | Fargate + ALB + CloudFront + Aurora + EFS + VPC |
| `modules/wordpress-all-in-one` | Single-EC2 WordPress via docker-compose |

Each environment and module has its own README with setup steps and variables.

## Usage

- **Prerequisites:** Terraform (the version in `.terraform-version`, which tfenv, tfswitch and mise pick up), plus an AWS account to deploy.
- **Validate:** static checks run without AWS credentials:

  ```bash
  terraform -chdir=environments/production init -backend=false
  terraform -chdir=environments/production validate
  ```

  This is what CI runs, alongside `tflint` and a [Trivy](https://trivy.dev) security scan. Both fail the build on new findings.
- **Test:** each module has plan-only tests with mocked providers, so they also need no AWS credentials:

  ```bash
  terraform -chdir=modules/wordpress-enterprise init -backend=false
  terraform -chdir=modules/wordpress-enterprise test
  ```
- **Docs:** the input and output tables in the module READMEs are generated. After changing variables or outputs, run `for dir in modules/*/; do terraform-docs -c .terraform-docs.yml "$dir"; done`; CI fails if they're out of date.
- **Deploy:** see the per-environment READMEs. `terraform apply` provisions billable AWS resources (Fargate, Aurora, ALB, CloudFront, NAT gateways).
