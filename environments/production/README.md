# Production environment

Production WordPress environment running on Fargate/ECS with autoscaling and RDS.

## Terraform setup

### Initialize

```
terraform init
```

### Create environment

Set `site_domain` (required) and any other variables in `variables.tf`, or in a `.tfvars` file. Set `hosted_zone_name` too if the site's subdomain has its own Route 53 hosted zone.

Then,
```
terraform apply
```

### Tear down

Deletion protection is on by default for the database and load balancer, so turn it off before destroying:

```
terraform apply -var deletion_protection=false
terraform destroy -var deletion_protection=false
```

Destroying the database leaves a final snapshot, which you can delete once you no longer need it.

## More information

See `/modules/wordpress-enterprise/README.md` for more details.
