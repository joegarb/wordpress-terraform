# WordPress All-in-One EC2

WordPress and MySQL on a single EC2 using docker compose, suitable for a dev or staging environment only. SSL and SFTP are included, as well as support for using private docker images from ECR. Also, scheduled downtime for cost savings when not in use.

## Features

### SSL

Enable SSL by setting the letsencrypt_email variable and running `terraform apply`.

### Shell access

Use Session Manager (no open ports needed). Install the [Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html) first (on macOS: `brew install --cask session-manager-plugin`):

```
aws ssm start-session --target {instance_id} \
  --document-name AWS-StartInteractiveCommand \
  --parameters command="sudo su - ec2-user"
```

This lands you as `ec2-user` in `/home/ec2-user`, next to `docker-compose.yml`. A plain `aws ssm start-session --target {instance_id}` also works, but logs you in as `ssm-user`.

You can also connect from the browser with EC2 Instance Connect: in the EC2 console, select the instance and choose Connect.

Or, if you enabled SSH with the enable_public_ssh variable and specified a key_name:

```
ssh -i {private_key} ec2-user@{site_domain}
```

### SQL

MySQL only listens on the instance itself, so connect through a tunnel. With Session Manager:
```
aws ssm start-session --target {instance_id} --document-name AWS-StartPortForwardingSession --parameters portNumber=3306,localPortNumber=3308
```

Or with SSH:
```
ssh -N -L 3308:127.0.0.1:3306 -i {private_key} ec2-user@{site_domain}
```

Connect to database:
```
mysql -h 127.0.0.1 -P 3308 -u wordpress -p
```

### SFTP

SFTP access to the WordPress files requires first launching the SFTP service by running `docker compose --profile sftp up -d` on the EC2 instance.

Then,
```
sftp -P 2222 ftpuser@{site_domain}
```

Credentials are located within docker-compose.yml on the instance or can be specified with variables.

### Scheduled downtime

To save money, the EC2 instance can be scheduled to shut down during specified time periods (such as overnight, weekends, etc). This is configurable via the variables scheduled_start, scheduled_stop, and others.

### Changing configuration

`terraform apply` applies changes to variables such as `image` or `wp_extra` by restarting the instance, so expect a minute or two of downtime. The site's content is kept. Some caveats:

- `docker-compose.yml` on the instance is rewritten on every boot, so change it through variables, not by editing it there.
- `db_username` and `db_password` can't be changed this way: MySQL only reads them when it first creates the database, so WordPress would lose its connection.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |
| <a name="requirement_cloudinit"></a> [cloudinit](#requirement\_cloudinit) | ~> 2.4 |
| <a name="requirement_random"></a> [random](#requirement\_random) | ~> 3.0 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_environment"></a> [environment](#input\_environment) | Environment name which will be prefixed on all the resources to be created | `string` | n/a | yes |
| <a name="input_site_domain"></a> [site\_domain](#input\_site\_domain) | The primary domain name of the website | `string` | n/a | yes |
| <a name="input_db_password"></a> [db\_password](#input\_db\_password) | Database password for WordPress | `string` | `null` | no |
| <a name="input_db_username"></a> [db\_username](#input\_db\_username) | Database username for WordPress | `string` | `"wordpress"` | no |
| <a name="input_enable_public_ssh"></a> [enable\_public\_ssh](#input\_enable\_public\_ssh) | When true, opens port 22 (SSH) to the internet (0.0.0.0/0). Defaults to false so there is no public SSH ingress. | `bool` | `false` | no |
| <a name="input_hosted_zone_name"></a> [hosted\_zone\_name](#input\_hosted\_zone\_name) | Name of the existing Route 53 hosted zone that serves DNS for site\_domain. Defaults to the apex/registered domain derived from site\_domain (e.g. "cloud.example.com" => "example.com"). Set this to site\_domain itself when you delegate the subdomain to its own hosted zone. | `string` | `null` | no |
| <a name="input_image"></a> [image](#input\_image) | Docker image for WordPress | `string` | `"wordpress"` | no |
| <a name="input_instance_type"></a> [instance\_type](#input\_instance\_type) | EC2 instance type | `string` | `"t3.small"` | no |
| <a name="input_key_name"></a> [key\_name](#input\_key\_name) | SSH key to attach to EC2 instance | `string` | `null` | no |
| <a name="input_letsencrypt_email"></a> [letsencrypt\_email](#input\_letsencrypt\_email) | Email address required to obtain a SSL cert from Lets Encrypt. If not specified, SSL will be disabled | `string` | `null` | no |
| <a name="input_scheduled_start"></a> [scheduled\_start](#input\_scheduled\_start) | Scheduler expression for starting the instance (use along with scheduled\_stop) | `string` | `"cron(0 7 ? * MON-FRI *)"` | no |
| <a name="input_scheduled_stop"></a> [scheduled\_stop](#input\_scheduled\_stop) | Scheduler expression for stopping the instance (such as during the night when it is not in use, or once weekly, etc) | `string` | `"cron(0 3 ? * TUE-SAT *)"` | no |
| <a name="input_scheduled_stop_enabled"></a> [scheduled\_stop\_enabled](#input\_scheduled\_stop\_enabled) | Whether to enable scheduled stop and start rules | `bool` | `false` | no |
| <a name="input_scheduled_stop_timezone"></a> [scheduled\_stop\_timezone](#input\_scheduled\_stop\_timezone) | Timezone for scheduled stop and start rules | `string` | `"America/New_York"` | no |
| <a name="input_sftp_password"></a> [sftp\_password](#input\_sftp\_password) | SFTP password | `string` | `null` | no |
| <a name="input_sftp_username"></a> [sftp\_username](#input\_sftp\_username) | SFTP username | `string` | `"ftpuser"` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | AWS Tags to add to all resources created (where possible); see https://aws.amazon.com/answers/account-management/aws-tagging-strategies/ | `map(any)` | `{}` | no |
| <a name="input_wp_debug"></a> [wp\_debug](#input\_wp\_debug) | Whether to enable WordPress debugging | `number` | `1` | no |
| <a name="input_wp_debug_log"></a> [wp\_debug\_log](#input\_wp\_debug\_log) | Whether to write WordPress debug logs. Requires wp\_debug to also be set. | `bool` | `true` | no |
| <a name="input_wp_extra"></a> [wp\_extra](#input\_wp\_extra) | Extra config to go into wp-config.php | `string` | `""` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_db_password"></a> [db\_password](#output\_db\_password) | Database password for WordPress (generated when not supplied via var.db\_password) |
| <a name="output_instance_id"></a> [instance\_id](#output\_instance\_id) | ID of the WordPress EC2 instance |
| <a name="output_public_ip"></a> [public\_ip](#output\_public\_ip) | Public IPv4 address of the WordPress EC2 instance |
| <a name="output_security_group_id"></a> [security\_group\_id](#output\_security\_group\_id) | ID of the instance security group |
| <a name="output_sftp_password"></a> [sftp\_password](#output\_sftp\_password) | SFTP password (generated when not supplied via var.sftp\_password) |
| <a name="output_site_url"></a> [site\_url](#output\_site\_url) | URL of the WordPress site |
<!-- END_TF_DOCS -->
