# Staging environment

Staging WordPress environment running on a single EC2 instance.

## Terraform setup

### Initialize

State is kept in S3; set up the bucket and `backend.hcl` first (see [Remote state](../../README.md#remote-state)). Then:

```
terraform init -backend-config=../../backend.hcl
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

### More than one staging environment

Each extra staging environment is a [workspace](https://developer.hashicorp.com/terraform/language/state/workspaces): this same folder, with its own state.

The steps above use the `default` workspace, which is the main staging environment. To add another, create a workspace and a tfvars file for it (with at least its own `site_domain`), then pass that file to every plan, apply and destroy in that workspace:

```
terraform workspace new staging2
terraform apply -var-file=staging2.tfvars
```

Its resources are named after the workspace (`staging2-...`), so environments can't collide.

Nothing in the folder shows which workspace is selected, so check before applying:

```
terraform workspace show            # the selected workspace
terraform workspace list            # all of them
terraform workspace select default  # back to the main staging environment
```

## More information

See the [wordpress-ec2 module](https://registry.terraform.io/modules/joegarb/wordpress-ec2/aws) for more details.
