# WordPress on Fargate

WordPress on ECS Fargate behind CloudFront and an ALB, with CPU-based autoscaling, Aurora Serverless v2 (MySQL 8.4) and shared EFS storage, suitable for a production deployment.

Originally based on https://github.com/futurice/terraform-examples/tree/master/aws/wordpress_fargate

## Features

### Shared WordPress files

All of `/var/www/html` is on EFS, so the site can be managed from wp-admin as usual: plugin, theme and core updates and media uploads are seen by every task.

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

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |
| <a name="requirement_random"></a> [random](#requirement\_random) | ~> 3.0 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_environment"></a> [environment](#input\_environment) | Environment name which will be prefixed on all the resources to be created | `string` | n/a | yes |
| <a name="input_site_domain"></a> [site\_domain](#input\_site\_domain) | The primary domain name of the website | `string` | n/a | yes |
| <a name="input_alb_domain"></a> [alb\_domain](#input\_alb\_domain) | Domain name for the load balancer, which CloudFront uses as its origin. Must be in the same hosted zone as site\_domain. Defaults to "origin.<site\_domain>". | `string` | `null` | no |
| <a name="input_db_max_capacity"></a> [db\_max\_capacity](#input\_db\_max\_capacity) | Maximum Aurora Serverless v2 capacity in ACUs | `number` | `2` | no |
| <a name="input_db_min_capacity"></a> [db\_min\_capacity](#input\_db\_min\_capacity) | Minimum Aurora Serverless v2 capacity in ACUs; see https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/aurora-serverless-v2.how-it-works.html | `number` | `1` | no |
| <a name="input_db_password"></a> [db\_password](#input\_db\_password) | Database password for WordPress | `string` | `null` | no |
| <a name="input_db_username"></a> [db\_username](#input\_db\_username) | Database username for WordPress | `string` | `"wordpress"` | no |
| <a name="input_deletion_protection"></a> [deletion\_protection](#input\_deletion\_protection) | Whether to protect the database and load balancer from deletion. To tear down, apply with this set to false first, then run terraform destroy. | `bool` | `true` | no |
| <a name="input_enable_direct_alb_access"></a> [enable\_direct\_alb\_access](#input\_enable\_direct\_alb\_access) | When true, the load balancer accepts HTTPS from the internet at alb\_domain, e.g. to debug around CloudFront. Defaults to false so only CloudFront can reach it. | `bool` | `false` | no |
| <a name="input_enable_ha_nat"></a> [enable\_ha\_nat](#input\_enable\_ha\_nat) | When true, runs one NAT gateway per availability zone so outbound traffic survives an AZ outage. Defaults to false: a single NAT gateway, at about a third of the cost. | `bool` | `false` | no |
| <a name="input_hosted_zone_name"></a> [hosted\_zone\_name](#input\_hosted\_zone\_name) | Name of the existing Route 53 hosted zone that serves DNS for site\_domain. Defaults to the apex/registered domain derived from site\_domain (e.g. "cloud.example.com" => "example.com"). Set this to site\_domain itself when you delegate the subdomain to its own hosted zone. | `string` | `null` | no |
| <a name="input_image"></a> [image](#input\_image) | Docker image for WordPress. Must support arm64, as the tasks run on Graviton. | `string` | `"wordpress"` | no |
| <a name="input_max_tasks"></a> [max\_tasks](#input\_max\_tasks) | Maximum number of WordPress tasks to scale out to under CPU load | `number` | `2` | no |
| <a name="input_min_tasks"></a> [min\_tasks](#input\_min\_tasks) | Minimum number of WordPress tasks to keep running | `number` | `1` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | AWS Tags to add to all resources created (where possible); see https://aws.amazon.com/answers/account-management/aws-tagging-strategies/ | `map(any)` | `{}` | no |
| <a name="input_task_cpu"></a> [task\_cpu](#input\_task\_cpu) | CPU units for each WordPress task (1024 = 1 vCPU) | `number` | `1024` | no |
| <a name="input_task_memory"></a> [task\_memory](#input\_task\_memory) | Memory in MiB for each WordPress task | `number` | `2048` | no |
| <a name="input_wp_debug"></a> [wp\_debug](#input\_wp\_debug) | Whether to enable WordPress debugging | `number` | `0` | no |
| <a name="input_wp_debug_log"></a> [wp\_debug\_log](#input\_wp\_debug\_log) | Whether to write WordPress debug logs to CloudWatch. Requires wp\_debug to also be set. | `bool` | `true` | no |
| <a name="input_wp_extra"></a> [wp\_extra](#input\_wp\_extra) | Extra config to go into wp-config.php | `string` | `""` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_alb_dns_name"></a> [alb\_dns\_name](#output\_alb\_dns\_name) | DNS name of the application load balancer |
| <a name="output_cloudfront_distribution_id"></a> [cloudfront\_distribution\_id](#output\_cloudfront\_distribution\_id) | ID of the CloudFront distribution, e.g. for cache invalidations |
| <a name="output_db_endpoint"></a> [db\_endpoint](#output\_db\_endpoint) | Writer endpoint of the Aurora cluster |
| <a name="output_db_password"></a> [db\_password](#output\_db\_password) | Database password for WordPress (generated when not supplied via var.db\_password) |
| <a name="output_ecs_cluster_name"></a> [ecs\_cluster\_name](#output\_ecs\_cluster\_name) | Name of the ECS cluster |
| <a name="output_ecs_service_name"></a> [ecs\_service\_name](#output\_ecs\_service\_name) | Name of the ECS service running WordPress |
| <a name="output_site_url"></a> [site\_url](#output\_site\_url) | URL of the WordPress site |
<!-- END_TF_DOCS -->
