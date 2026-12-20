# Staging environments 

Staging environments running on individual WordPress all-in-one EC2 instances.

## Terraform setup

### Initialize

Navigate into one of the individual staging environment folders, such as `staging1`.

State is kept in S3; set up the bucket and `backend.hcl` first (see [Remote state](../../README.md#remote-state)). If you copied `staging1` to make another environment, change the backend `key` in its `terraform.tf` first, or it will share staging1's state. Then:

```
terraform init -backend-config=../../../backend.hcl
```

### Create environment

Copy `terraform.tfvars.example` to `terraform.tfvars` and fill it in. `site_domain` is the only required variable, but you will likely want to also set `letsencrypt_email` to enable SSL. See `variables.tf` for all the variables that can be set.

Then,
```
terraform apply
```

### Tear down

```
terraform destroy
```

## More information

See `/modules/wordpress-all-in-one/README.md` for more details.
