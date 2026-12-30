<!--
  Header for the minimal example README. Edit this file, then run `just docs`
  (or ./Sort-LdoTerraform.ps1 -IncludeExamples) to regenerate the section between the markers.
  The example's main.tf is embedded into the README automatically (see .terraform-docs.yml).
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="200">
    </picture>
  </a>
</div>

# Minimal example

The smallest valid call to this module: one service account, required inputs only. It holds no
role, nobody can act as it, and it has no key. The environment comes from the Terraform workspace
(`terraform.workspace`), not a variable. Run it with `just e2e minimal`, which applies the stack
then always destroys it.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

```hcl
locals {
  region = lookup(var.regions, var.loc, "europe-west2")

  # An account id is unique in its project, not across Google Cloud, so it needs no random ending.
  account_id = "sa-${var.short}-${var.loc}-${terraform.workspace}-001"
}

# Minimal call: one account, required inputs only. It holds no role, nobody can act as it, and it
# has no key. A service account costs nothing.
module "service_account" {
  source = "../../"

  service_accounts = {
    (local.account_id) = {}
  }
}
```

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_google"></a> [google](#requirement\_google) | >= 8.0.0, < 9.0.0 |

## Providers

No providers.

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_service_account"></a> [service\_account](#module\_service\_account) | ../../ | n/a |

## Resources

No resources.

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_loc"></a> [loc](#input\_loc) | Outfix: short Google Cloud region code used in resource names (for example euw2). | `string` | `"euw2"` | no |
| <a name="input_regions"></a> [regions](#input\_regions) | Map of short region codes to Google Cloud region names. | `map(string)` | <pre>{<br/>  "eun1": "europe-north1",<br/>  "euw1": "europe-west1",<br/>  "euw2": "europe-west2",<br/>  "use1": "us-east1"<br/>}</pre> | no |
| <a name="input_short"></a> [short](#input\_short) | Infix: short product code used in resource names. | `string` | `"ldo"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_emails"></a> [emails](#output\_emails) | Map of account id to the account's email address. |
| <a name="output_members"></a> [members](#output\_members) | Map of account id to the account as an IAM member. |
<!-- END_TF_DOCS -->
