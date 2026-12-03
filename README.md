# Azure Infrastructure as Code — Terraform

Academic lab · Collège de Maisonneuve · Fall 2026

Automated Azure infrastructure using Terraform and Azure CLI. The project demonstrates repeatable deployment, environment isolation, SSH access control and resource cleanup.

## Verified lab results

| Check | Observed result |
|---|---|
| DEV and TEST deployment | 16 resources added |
| Repeat plan | No changes |
| Third environment (PROD) | Plan only: 8 additional resources |
| SSH evidence | Both VM hostnames recorded |
| Cleanup | 16 resources destroyed |

These are historical lab results, not a current cloud inventory. The [evidence summaries](preuves/) were sanitized for publication; they are not raw logs.

## Architecture

```mermaid
flowchart TD
  TF[Terraform / Azure CLI] --> DEV[DEV resource group]
  TF --> TEST[TEST resource group]
  DEV --> DV[DEV VNet / subnet / NSG]
  TEST --> TV[TEST VNet / subnet / NSG]
  DV --> VM1[Ubuntu VM / NIC / Public IP]
  TV --> VM2[Ubuntu VM / NIC / Public IP]
```

Each environment defines eight resources through `for_each`: resource group, virtual network, subnet, public IP, NSG, NIC, subnet/NSG association and Linux VM. The recorded deployment used Belgium Central and Standard_B2ts_v2.

## Reproduce in your own lab

Prerequisites: Terraform >= 1.5, Azure CLI, authorized Azure subscription, available regional quota, SSH key pair and a trusted source IPv4 CIDR. Azure resources may incur charges.

1. Run `az login` and set `ARM_SUBSCRIPTION_ID` to your own subscription ID locally.
2. Copy `terraform.tfvars.example` to `terraform.tfvars`; replace the documentation-only CIDR with your trusted source. The public repository no longer defaults to institutional network ranges.
3. Confirm the region and VM SKU are permitted and the SSH public key exists.
4. Run:

```bash
terraform init
terraform fmt -recursive
terraform validate
terraform plan
# Review the plan before deploying:
terraform apply
terraform plan
terraform destroy
```

Review the destroy plan and verify cleanup in your subscription. Never run against production without appropriate approval.

## Files

- `main.tf`: provider and infrastructure resources.
- `variables.tf`: environment, SSH and VM inputs.
- `outputs.tf`: VM IP and SSH command outputs (local only).
- `tp3.auto.tfvars`: historical lab region/prefix.
- `terraform.tfvars.example`: documentation-only example.
- `preuves/`: sanitized historical result summaries.

## Security and limitations

SSH password authentication is disabled. Configure restricted source CIDRs explicitly. With no CIDRs, no custom inbound SSH allow rule is created; Azure default rules still apply. Both SSH source inputs reject /0. Never commit state, keys, local variable files or unredacted logs. Earlier commits may still retain historical metadata; this documentation update does not rewrite history. The public configuration changes have not been redeployed or independently tested.

Academic lab; not a production reference architecture. Portfolio documentation edited with AI assistance.

## Academic portfolio

[View the complete academic portfolio index](docs/portfolio.md), including related infrastructure, monitoring and security case studies.
