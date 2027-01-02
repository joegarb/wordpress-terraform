# WordPress on AWS: example deployment

A working example of deploying WordPress on AWS with two Terraform modules published on the Terraform Registry: production on [`wordpress-fargate`](https://registry.terraform.io/modules/joegarb/wordpress-fargate/aws) and staging on [`wordpress-ec2`](https://registry.terraform.io/modules/joegarb/wordpress-ec2/aws). The module code lives in its own repos; this repo holds the environments that use them, on different infrastructure tiers to save cost.

In production, the WordPress files live on EFS, shared by every task, rather than being baked into the image. This is so that the site behaves like ordinary WordPress, and someone who knows WordPress but not this infrastructure can manage it from wp-admin, installing and updating plugins, themes and core as usual.

## Environments

- **Production — [`wordpress-fargate`](https://registry.terraform.io/modules/joegarb/wordpress-fargate/aws)** ([source](https://github.com/joegarb/terraform-aws-wordpress-fargate)): a highly-available, containerized stack (diagram below).
- **Staging — [`wordpress-ec2`](https://registry.terraform.io/modules/joegarb/wordpress-ec2/aws)** ([source](https://github.com/joegarb/terraform-aws-wordpress-ec2)): a single EC2 instance running WordPress via docker-compose, with scheduled stop/start to save money while idle.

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

## Usage

- **Prerequisites:** Terraform (the version in `.terraform-version`, which tfenv, tfswitch and mise pick up), plus an AWS account to deploy.
- **Validate:** static checks run without AWS credentials:

  ```bash
  terraform -chdir=environments/production init -backend=false
  terraform -chdir=environments/production validate
  ```

  This is what CI runs, alongside `tflint` and a [Trivy](https://trivy.dev) security scan. Both fail the build on new findings.
- **Module changes:** the modules live in their own repos, with their tests. To try an unreleased change here, point an environment's `source` at a local checkout (e.g. `../../../terraform-aws-wordpress-fargate`) and drop `version`, then switch back once it's released.
- **Deploy:** see the per-environment READMEs. `terraform apply` provisions billable AWS resources (Fargate, Aurora, ALB, CloudFront, NAT gateways).

## Remote state

Each environment keeps its state in an S3 bucket, with locking. Create the bucket once, outside this repo's Terraform:

```bash
BUCKET=my-terraform-state-bucket   # must be globally unique
aws s3api create-bucket --bucket "$BUCKET" --region us-east-1
aws s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled
aws s3api put-public-access-block --bucket "$BUCKET" \
  --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
```

Then copy `backend.hcl.example` to `backend.hcl` (gitignored), set the bucket name, and run `terraform init -backend-config=<path to backend.hcl>` in each environment. If an environment already has local state, add `-migrate-state` to copy it into the bucket.

To use local state instead (fine for trying it out, but not for real use), add an `override.tf` (gitignored) to the environment folder containing `terraform { backend "local" {} }`, then run a plain `terraform init`.
