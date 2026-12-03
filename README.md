# Azure Infrastructure as Code — Terraform

Automated deployment of a Microsoft Azure infrastructure with Terraform, without creating any resource manually in the Azure portal. School project (420-5R3 Automatisation, Collège de Maisonneuve, fall 2026).

## What was deployed

16 Azure resources across two environments (DEV and TEST), built with `for_each`, variables and outputs:

- Virtual networks and subnets
- Linux virtual machines (Ubuntu, Standard_B2ts_v2)
- Network Security Groups (SSH only)
- Region: Belgium Central (`belgiumcentral`)

A third environment (PROD) was simulated with `terraform plan` (8 additional resources) without deploying it. The infrastructure was fully destroyed afterwards (`terraform destroy`), so no resource is left running.

## Files

- `main.tf` — resources, locals and outputs
- `variables.tf` — input variables
- `outputs.tf` — outputs
- `tp3.auto.tfvars` — environment values (prefix, region)
- `preuves/` — `plan`, `apply` and `destroy` logs proving the deployment and the cleanup

## Usage

```bash
terraform init
terraform plan
terraform apply
terraform destroy
```

The Azure subscription comes from the `ARM_SUBSCRIPTION_ID` environment variable (`az login`). No credential is stored in this repository.
