<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform Google Service Account

Terraform module for Google Cloud service accounts that never have a key: the accounts, who may act
as each one, and the roles each one holds on a project.

[![CI](https://github.com/libre-devops/terraform-google-service-account/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-google-service-account/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-google-service-account?sort=semver&label=release)](https://github.com/libre-devops/terraform-google-service-account/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-google-service-account)](./LICENSE)

---

## Overview

The key of the `service_accounts` map is the account id, the first part of the account's email
address. One account with nothing set (`{}`) is a complete call, and each account is built with
these defaults:

| Setting | Default | Why |
|---------|---------|-----|
| A key | There is no input for one | A key is a long-lived password in a file. Google's advice is to use one only when there is no alternative, and an organisation made since May 2024 blocks them by policy. Nothing this module builds needs one. |
| `iam_members` | None | Nobody can act as a new account until you say who. `allUsers` and `allAuthenticatedUsers` are refused. |
| `project_roles` | None | A new account holds no role. Every role it gets is one you wrote down. |
| How a grant is made | One member added to one role | The module uses the `_iam_member` resources, which leave every other grant on the account or the project alone. The `_iam_binding` and `_iam_policy` resources replace what is there. |
| `disabled` | `false` | Set it to true to turn an account off without deleting it. |

The plan warns, and goes on, when an `iam_members` member is every identity in a pool (a
`principalSet://` that ends in `/*`), when a `project_roles` entry is a basic role, and when one
would let the account act as every service account in the project. Everything else the provider
has for the three resources is an input too: `display_name`, `description`, an IAM `condition` on
either kind of grant, `create_ignore_already_exists`, `deletion_policy` and `timeouts`.

Two things are settled outside the module. The workload identity pool and provider that an outside
identity comes in through belong to the platform: the
[organisation bootstrap](https://github.com/libre-devops/terraform-gcp-org-bootstrap) makes the one
that GitHub Actions uses. And a role on anything smaller than a project (a bucket, a secret, a key)
is granted where that thing is built, with this module's `members` output.

The outputs are maps by account id: `emails`, `members` (`serviceAccount:<email>`), `names`, `ids`
and `unique_ids`, plus the full resources in `service_accounts`, `service_account_iam_members` and
`project_iam_members`. Each output that hands an account to another resource waits for the
account's grants too, so nothing uses an account before it holds its roles.

### No keys

There are three ways to use a service account, and none of them needs a key:

| Where the code runs | How it becomes the account | What the module grants |
|---------------------|----------------------------|------------------------|
| Outside Google Cloud: GitHub Actions, another cloud, a cluster elsewhere | [Workload identity federation](https://cloud.google.com/iam/docs/workload-identity-federation): it swaps the token its own platform gives it for a short-lived Google one | `roles/iam.workloadIdentityUser` on the account, to a `principal://` or `principalSet://` in a workload identity pool |
| A person's terminal, or another service account | [Impersonation](https://cloud.google.com/iam/docs/service-account-impersonation): it asks Google for short-lived credentials for the account | `roles/iam.serviceAccountTokenCreator` on the account |
| Inside Google Cloud: a Cloud Run service, a virtual machine, a job | The account is attached to the resource, and the code gets its credentials from the platform | `roles/iam.serviceAccountUser` on the account, to whoever deploys the resource |

All three go in `iam_members`, as a role on the one account. Given on the project instead, the same
roles reach every service account in it, which is why the plan warns when `project_roles` holds one.

### Naming an account

An account id is 6 to 30 lower case letters, digits and hyphens, and can never be changed. It is
unique in its project, not across Google Cloud, so it needs no random ending, and Terraform knows it
at plan because it is the key of the map. The examples use the Libre DevOps pattern
(`sa-ldo-euw2-dev-001`). Google suggests an id that says what the account is for, one account for
each application, and a `description` that names a contact. Do not put anything sensitive in an id:
it is part of an email address, which audit logs and allow policies show.

### Cost

Service accounts and the grants on them cost nothing: Google does not charge for IAM. How many
accounts a project may hold is a quota, which varies from project to project.

### Things to know

- **A deleted account can usually be brought back for 30 days**, by its numeric id (the
  `unique_ids` output), and not after. An account made again under the same id is a different
  identity: it holds none of the roles the old one had, and while it exists the old one cannot be
  brought back. Google suggests disabling an account you are unsure about before you delete it.
- **`disabled = true` on a new account takes two applies.** The provider cannot create an account
  that is already disabled: it creates the account enabled, and the next apply disables it.
- **A grant takes time to work everywhere.** Google says a change to an allow policy typically takes
  2 minutes, and can take 7 or longer. The provider waits for a new account to be readable before
  it goes on, and the outputs wait for the grants, but a workload that starts in the same apply
  may still be refused for a short while.
- **A role is written in full**: `roles/<name>`, or `projects/<project>/roles/<name>` or
  `organizations/<id>/roles/<name>` for a custom one.

## Azure equivalent

| Azure                                                             | Google Cloud                 | Notes                                                                                                                                                                                                                                                                                                                                                            |
|-------------------------------------------------------------------|------------------------------|------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| User-assigned managed identity                                    | Service account              | Both are an identity made on its own and then attached to the resources that run the code. A managed identity sits in a resource group and has a region. A service account sits in a project and has no region. A managed identity's credentials are never in your hands. A service account can have a key, which this module has no input for.                  |
| Federated identity credential (workload identity federation)      | Workload Identity Federation | In Azure the trust is written on the identity: an issuer, a subject and an audience. In Google Cloud the issuer is trusted once, by a workload identity pool and its provider, and each account then says which identities from the pool may act as it. That is `iam_members` with `roles/iam.workloadIdentityUser`. This module makes that grant, not the pool. |
| Azure RBAC                                                        | IAM                          | A role assignment in Azure is a role binding in an allow policy in Google Cloud. Azure assigns at a management group, a subscription, a resource group or a resource. Google Cloud grants on an organisation, a folder, a project or a resource. `project_roles` grants on a project only.                                                                       |
| Microsoft Entra application with a client secret or a certificate | Service account key          | Not in this module, on purpose: both are credentials that somebody has to store and rotate.                                                                                                                                                                                                                                                                      |
| Azure Policy                                                      | Organisation Policy Service  | Blocking keys for everybody is a constraint on the organisation (`iam.managed.disableServiceAccountKeyCreation`), which Google turns on for organisations made since May 2024.                                                                                                                                                                                   |

Libre DevOps Azure module: [terraform-azurerm-user-assigned-managed-identity](https://github.com/libre-devops/terraform-azurerm-user-assigned-managed-identity).

## Usage

```hcl
module "service_account" {
  source  = "libre-devops/service-account/google"
  version = "~> 8.0"

  service_accounts = {
    "sa-ldo-euw2-dev-001" = {
      display_name = "Example application"
      description  = "Runs the example application. Owner: platform@example.com."

      project_roles = {
        logs = { role = "roles/logging.logWriter" }
      }
    }
  }
}

# The member is what a grant on any other resource takes. Read from the module, it waits for the
# account and for its roles.
resource "google_storage_bucket_iam_member" "reader" {
  bucket = module.storage_bucket.names[local.bucket_name]
  role   = "roles/storage.objectViewer"
  member = module.service_account.members["sa-ldo-euw2-dev-001"]
}
```

A GitHub repository that deploys as the account, with no key and no secret. The attribute has to be
one the pool's provider maps, and `var.workload_identity_pool_name` is the pool's full name
(`projects/<number>/locations/global/workloadIdentityPools/<pool>`):

```hcl
  service_accounts = {
    "sa-ldo-euw2-dev-001" = {
      iam_members = {
        github = {
          role   = "roles/iam.workloadIdentityUser"
          member = "principalSet://iam.googleapis.com/${var.workload_identity_pool_name}/attribute.repository/my-org/my-repo"
        }
      }
    }
  }
```

An account in one call cannot name an account from the same call in `iam_members`, because a module
cannot read its own outputs. Make the account that does the using in a call of its own, as the
complete example does.

## Examples

- [`examples/minimal`](./examples/minimal) - one account, required inputs only.
- [`examples/complete`](./examples/complete) - an account a pipeline deploys with, and two accounts
  it may use: one with a role on the project, one with a role behind an IAM condition.

## Terraform tests

[`tests/defaults.tftest.hcl`](./tests/defaults.tftest.hcl) holds the module's own tests, run by
`just test` and in CI. They run with the provider mocked, so they need no credentials: each
default, each grant and the warning it can raise, and each input the module refuses.

## Terraform policy

[`policies`](./policies) holds [Terraform policies](https://developer.hashicorp.com/terraform/policy) for
the resources this module manages. In an HCP Terraform or Terraform Enterprise policy set they check
every plan, whichever module or resource block a resource comes from.

| Policy | Resource | What it asks for |
|--------|----------|------------------|
| `service_account_member_not_public` | `google_service_account_iam_member` | Set `member` to a named principal, not `allUsers` or `allAuthenticatedUsers`, so that nobody on the internet can act as the account. |
| `service_account_member_not_whole_pool` | `google_service_account_iam_member` | Set `member` to a subject, a group or an attribute value in a pool, not to every identity in it (a `principalSet://` that ends in `/*`). |
| `service_account_role_not_basic` | `google_project_iam_member` | Give a service account the roles its job needs, not a basic role (owner, editor, viewer, admin, writer or reader). Grants to anything but a service account are not asked. |
| `service_account_act_as_role_not_on_project` | `google_project_iam_member` | Grant a role that lets its holder act as a service account on the one account, not on the project, where it reaches every account. |
| `service_account_key_not_created` | `google_service_account_key` | Do not create a key. This module never does; the policy says so for the rest of the plan. |

They warn and never stop a run, and the module works the same without them. To use them, copy the
folder at a release tag into the repository behind your policy set, and raise `enforcement_level` on
the ones that should stop a run. They need Terraform 1.17 or later. `just policy` checks them with
[`tfpolicy`](https://developer.hashicorp.com/terraform/policy/install), and the
[Terraform policy standards](https://libredevops.org/docs/documents/terraform-policy-standards) say how
they are written.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module (the same engine the `libre-devops/terraform-gcp` action runs in CI). Install
just with `brew install just`, or `uv tool add rust-just` then `uv run just <recipe>`.

Run `just` to list recipes: `just update-ldo-pwsh` (install or force-update LibreDevOpsHelpers from
PSGallery), `just validate`, `just scan` (Trivy only), `just pwsh-analyze` (PSScriptAnalyzer only),
`just schema-coverage` (every provider argument and block exposed; needs uv), `just plan`,
`just apply`, `just destroy`, `just e2e`, `just test`, `just policy` (the Terraform policies and
their tests; needs tfpolicy), and `just docs`. The plan, apply and destroy recipes mirror the
action: they read the state bucket from `GCP_TFSTATE_BUCKET` and sign in with your own
`gcloud auth application-default login`, with no keys. `just e2e` applies an example then always
destroys it, defaulting to `minimal`, so nothing is left running. Releasing is also `just`:
`just increment-release [patch|minor|major]` bumps, tags, and publishes a GitHub release, and the
Terraform Registry picks up the tag.

## Security scan exceptions

This module is scanned with [Trivy](https://github.com/aquasecurity/trivy); HIGH and CRITICAL
findings fail the build. Any waiver is a deliberate, reviewed decision, never a way to quiet a
finding that should be fixed. Waivers live in [`.trivyignore.yaml`](./.trivyignore.yaml) (the
machine-applied source of truth, passed to Trivy with `--ignorefile`) and are mirrored in the table
below so the reason is auditable.

| Trivy ID | Resource | Finding | Justification |
|----------|----------|---------|---------------|
| _None_   |          |         |               |

To add an exception: add an entry to `.trivyignore.yaml` (`id`, optional `paths` to scope it, and a
`statement` recording why), then add a matching row here. Both the file and this table are reviewed
in the pull request.

## Reference

The Requirements, Providers, Inputs, Outputs, and Resources below are generated by `terraform-docs`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_google"></a> [google](#requirement\_google) | >= 8.0.0, < 9.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_google"></a> [google](#provider\_google) | >= 8.0.0, < 9.0.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [google_project_iam_member.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/project_iam_member) | resource |
| [google_service_account.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/service_account) | resource |
| [google_service_account_iam_member.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/service_account_iam_member) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_project"></a> [project](#input\_project) | Id of the project to create the service accounts in. Unset means the provider's project. | `string` | `null` | no |
| <a name="input_service_accounts"></a> [service\_accounts](#input\_service\_accounts) | Service accounts to create, keyed by account id. The id is the first part of the account's<br/>email address (ID@PROJECT.iam.gserviceaccount.com), is unique in its project and can never<br/>be changed: 6 to 30 lower case letters, digits and hyphens, starting with a letter.<br/><br/>Secure defaults: there is no input for a key, so the module cannot make a credential that has<br/>to be stored, rotated or leaked; an account holds no role until project\_roles gives it one; and<br/>nobody can act as it until iam\_members says who. Both are also how Google makes an account,<br/>and the module keeps them that way.<br/><br/>display\_name is what the console shows (100 bytes at most). description is where Google<br/>suggests putting what the account is for and who to ask about it (256 bytes at most).<br/><br/>disabled = true turns the account off without deleting it, which is what Google suggests<br/>before deleting one you are unsure about. The provider cannot create an account that is<br/>already disabled: a new account is created enabled, and the next apply disables it.<br/><br/>iam\_members says who may use the account, keyed by a name of your choosing. Each one grants<br/>one role on the account itself to one member, and leaves every other grant on the account<br/>alone. roles/iam.workloadIdentityUser lets an identity from a workload identity pool act as<br/>the account, which is the keyless way in from GitHub Actions, another cloud or a cluster.<br/>roles/iam.serviceAccountTokenCreator lets a principal impersonate it with short-lived tokens.<br/>roles/iam.serviceAccountUser lets a principal attach it to a resource, such as a Cloud Run<br/>service. member takes any IAM principal (user:, group:, serviceAccount:, principal:// or<br/>principalSet://) except allUsers and allAuthenticatedUsers, which are refused: nobody on the<br/>internet should be able to act as a service account. A principalSet:// that ends in /* is<br/>every identity in a pool, and the plan warns about it.<br/><br/>project\_roles says what the account may do, keyed by a name of your choosing. Each one grants<br/>one role on a project to the account, and leaves every other grant on the project alone.<br/>project is the project that holds the role; unset means the account's own. The plan warns on a<br/>basic role (roles/owner, roles/editor, roles/viewer, roles/admin, roles/writer, roles/reader),<br/>and on a role that would let the account act as every service account in the project. A role<br/>on anything smaller than a project (a bucket, a secret, a key) is granted where that thing is<br/>built, with the members output.<br/><br/>condition, on either kind of grant, is an IAM condition: a title, a Common Expression Language<br/>expression and an optional description. A legacy basic role (roles/owner, roles/editor,<br/>roles/viewer) cannot take one.<br/><br/>create\_ignore\_already\_exists = true takes over an account of the same id that already exists<br/>instead of failing. Terraform then manages, and on destroy deletes, an account it did not make.<br/>deletion\_policy takes DELETE, PREVENT or ABANDON; unset uses the provider's default (DELETE).<br/>timeouts sets the create timeout; unset uses the provider's default. | <pre>map(object({<br/>    display_name = optional(string)<br/>    description  = optional(string)<br/>    disabled     = optional(bool, false)<br/><br/>    iam_members = optional(map(object({<br/>      role   = string<br/>      member = string<br/>      condition = optional(object({<br/>        title       = string<br/>        expression  = string<br/>        description = optional(string)<br/>      }))<br/>    })), {})<br/><br/>    project_roles = optional(map(object({<br/>      role    = string<br/>      project = optional(string)<br/>      condition = optional(object({<br/>        title       = string<br/>        expression  = string<br/>        description = optional(string)<br/>      }))<br/>    })), {})<br/><br/>    create_ignore_already_exists = optional(bool)<br/>    deletion_policy              = optional(string)<br/><br/>    timeouts = optional(object({<br/>      create = optional(string)<br/>    }), {})<br/>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_emails"></a> [emails](#output\_emails) | Map of account id to the account's email address, which is what a resource takes to have the account attached to it. |
| <a name="output_ids"></a> [ids](#output\_ids) | Map of account id to the account's id, in the form projects/PROJECT/serviceAccounts/EMAIL. |
| <a name="output_members"></a> [members](#output\_members) | Map of account id to the account as an IAM member (serviceAccount:EMAIL), which is what a grant on a bucket, a secret or any other resource takes. |
| <a name="output_names"></a> [names](#output\_names) | Map of account id to the account's fully-qualified name, which is what the service account IAM resources take as service\_account\_id. |
| <a name="output_project_iam_members"></a> [project\_iam\_members](#output\_project\_iam\_members) | The full google\_project\_iam\_member resources, keyed "account\|grant": the roles the accounts hold on a project. |
| <a name="output_service_account_iam_members"></a> [service\_account\_iam\_members](#output\_service\_account\_iam\_members) | The full google\_service\_account\_iam\_member resources, keyed "account\|grant": who may use the accounts. |
| <a name="output_service_accounts"></a> [service\_accounts](#output\_service\_accounts) | The full google\_service\_account resources, keyed by account id. |
| <a name="output_unique_ids"></a> [unique\_ids](#output\_unique\_ids) | Map of account id to the account's unique numeric id. Google grants roles to this id, not to the email address, so an account that is deleted and made again under the same id is a different identity. |
<!-- END_TF_DOCS -->
