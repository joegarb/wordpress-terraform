# Production environment

Production WordPress environment running on Fargate/ECS with autoscaling and RDS.

## Terraform setup

### Initialize

State is kept in S3; set up the bucket and `backend.hcl` first (see [Remote state](../../README.md#remote-state)). Then:

```
terraform init -backend-config=../../backend.hcl
```

### Create environment

Copy `terraform.tfvars.example` to `terraform.tfvars` and fill it in. `site_domain` is required; see `variables.tf` for all the variables that can be set.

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

See the [wordpress-fargate module](https://registry.terraform.io/modules/joegarb/wordpress-fargate/aws) for more details.
