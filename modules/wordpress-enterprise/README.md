# WordPress on Fargate

WordPress on ECS Fargate behind CloudFront and an ALB, with CPU-based autoscaling, Aurora Serverless v2 (MySQL 8.4) and shared EFS storage, suitable for a production deployment.

Originally based on https://github.com/futurice/terraform-examples/tree/master/aws/wordpress_fargate

## Features

### DNS and certificates

The site is served by CloudFront at `site_domain`, and CloudFront reaches the load balancer at `alb_domain` (default `origin.<site_domain>`). Both names need to be in the Route 53 hosted zone given by `hosted_zone_name` (default: the apex domain of `site_domain`). ACM certificates are created and validated automatically. By default the load balancer only accepts traffic from CloudFront; set `enable_direct_alb_access = true` to reach it directly at `alb_domain`, e.g. to debug around CloudFront.

### Cost

By default the VPC has a single NAT gateway. Set `enable_ha_nat = true` to run one per availability zone, so outbound traffic survives an AZ outage, at about three times the NAT cost.

## Tips

### View logs

Enable debugging with the `wp_debug` variable, and then WordPress logs will be directed to Cloudwatch by default.

### Connect to a running container

ECS Exec is enabled. It needs the [Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html) on your machine (on macOS: `brew install --cask session-manager-plugin`). Then:

```
TASK=$(aws ecs list-tasks --cluster {environment} --query 'taskArns[0]' --output text)
aws ecs execute-command --cluster {environment} --task $TASK --container wordpress --interactive --command /bin/bash
```
