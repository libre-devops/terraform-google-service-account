<!--
  Header for the complete example README. Edit this file, then run `just docs`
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

# Complete example

Three service accounts: one that a pipeline deploys with, one that an application runs as and one
that a nightly job runs as. The last two each hold one narrow role on the project, one of them
behind an IAM condition, and each names the deployer as the one identity that may use it. No
account has a key. The environment comes from the Terraform workspace (`terraform.workspace`), not
a variable. Run it with `just e2e complete`, which applies the stack then always destroys it.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

```hcl
locals {
  region = lookup(var.regions, var.loc, "europe-west2")

  # An account id is unique in its project, not across Google Cloud, so it needs no random ending.
  app_id      = "sa-${var.short}-${var.loc}-${terraform.workspace}-app-001"
  deployer_id = "sa-${var.short}-${var.loc}-${terraform.workspace}-dep-001"
  job_id      = "sa-${var.short}-${var.loc}-${terraform.workspace}-job-001"
}

# The account a pipeline deploys with. It is made on its own, so that the accounts below can name it
# in iam_members: a module call cannot read its own outputs.
module "deployer" {
  source = "../../"

  service_accounts = {
    (local.deployer_id) = {
      display_name = "Example deployer"
      description  = "Deploys the example application. Owner: platform@example.com."
    }
  }
}

# Complete call: what an application runs as and what a nightly job runs as, each with the one role
# its work needs and the one identity that may use it. No account has a key.
module "service_account" {
  source = "../../"

  service_accounts = {
    # The application reads metrics and nothing else. The deployer may attach the account to the
    # service that runs the application, and may not impersonate it.
    (local.app_id) = {
      display_name = "Example application"
      description  = "Runs the example application. Owner: platform@example.com."

      project_roles = {
        metrics = { role = "roles/monitoring.viewer" }
      }

      iam_members = {
        deployer = {
          role   = "roles/iam.serviceAccountUser"
          member = module.deployer.members[local.deployer_id]
        }
      }

      timeouts = { create = "10m" }
    }

    # The job reads objects, and the condition keeps that to the buckets that hold reports. The
    # deployer may impersonate the account to try the job out, until the end of 2030.
    (local.job_id) = {
      display_name = "Example nightly job"
      description  = "Reads the reports each night. Owner: platform@example.com."

      project_roles = {
        reports = {
          role = "roles/storage.objectViewer"
          condition = {
            title       = "report_buckets_only"
            description = "Objects in the report buckets, and in no other bucket."
            expression  = "resource.name.startsWith(\"projects/_/buckets/bkt-${var.short}-${var.loc}-${terraform.workspace}-reports\")"
          }
        }
      }

      iam_members = {
        deployer = {
          role   = "roles/iam.serviceAccountTokenCreator"
          member = module.deployer.members[local.deployer_id]
          condition = {
            title       = "until_the_end_of_2030"
            description = "For as long as the job is being tried out."
            expression  = "request.time < timestamp(\"2031-01-01T00:00:00Z\")"
          }
        }
      }
    }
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
| <a name="module_deployer"></a> [deployer](#module\_deployer) | ../../ | n/a |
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
| <a name="output_deployer_email"></a> [deployer\_email](#output\_deployer\_email) | Email address of the account the pipeline deploys with. |
| <a name="output_emails"></a> [emails](#output\_emails) | Map of account id to the account's email address. |
| <a name="output_members"></a> [members](#output\_members) | Map of account id to the account as an IAM member. |
| <a name="output_project_roles"></a> [project\_roles](#output\_project\_roles) | Map of "account\|grant" to the role the account holds on the project. |
| <a name="output_who_may_use"></a> [who\_may\_use](#output\_who\_may\_use) | Map of "account\|grant" to the role given on the account. |
<!-- END_TF_DOCS -->
