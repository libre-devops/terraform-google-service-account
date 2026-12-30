# Service accounts keyed by account id, with the grants that make one usable without a key: who may
# act as it (a role on the account itself) and what it may do (a role on a project).
#
# There is no key resource here, on purpose. A workload outside Google Cloud reaches an account
# through workload identity federation, a person or another account through impersonation, and a
# workload inside Google Cloud by having the account attached to it. None of them needs a key.

locals {
  # One instance per (account, grant), keyed "account|grant". The keys come from the keys of the
  # input maps only, so they are known at plan even when a member is not.
  iam_members = {
    for item in flatten([
      for account_id, account in var.service_accounts : [
        for grant_name, grant in account.iam_members : {
          key        = "${account_id}|${grant_name}"
          account_id = account_id
          role       = grant.role
          member     = grant.member
          condition  = grant.condition
        }
      ]
    ]) : item.key => item
  }

  project_roles = {
    for item in flatten([
      for account_id, account in var.service_accounts : [
        for grant_name, grant in account.project_roles : {
          key        = "${account_id}|${grant_name}"
          account_id = account_id
          role       = grant.role
          project    = grant.project
          condition  = grant.condition
        }
      ]
    ]) : item.key => item
  }

  # Google's basic roles: the three legacy ones and the three that replace them.
  basic_roles = ["roles/owner", "roles/editor", "roles/viewer", "roles/admin", "roles/writer", "roles/reader"]

  # Roles that let their holder act as a service account. On a project they reach every account in it.
  act_as_roles = [
    "roles/iam.serviceAccountUser",
    "roles/iam.serviceAccountTokenCreator",
    "roles/iam.serviceAccountOpenIdTokenCreator",
    "roles/iam.workloadIdentityUser",
  ]
}

resource "google_service_account" "this" {
  for_each = var.service_accounts

  account_id   = each.key
  project      = var.project
  display_name = each.value.display_name
  description  = each.value.description

  # The provider does not send this when it creates the account: a new account that asks to be
  # disabled is created enabled, and disabled by the next apply.
  disabled = each.value.disabled

  create_ignore_already_exists = each.value.create_ignore_already_exists
  deletion_policy              = each.value.deletion_policy

  timeouts {
    create = each.value.timeouts.create
  }
}

# Who may use the account. google_service_account_iam_member adds one member to one role and leaves
# the rest of the account's allow policy alone, unlike the _binding and _policy resources, which
# replace what is there.
resource "google_service_account_iam_member" "this" {
  for_each = local.iam_members

  service_account_id = google_service_account.this[each.value.account_id].name
  role               = each.value.role
  member             = each.value.member

  dynamic "condition" {
    for_each = each.value.condition == null ? [] : [each.value.condition]

    content {
      title       = condition.value.title
      expression  = condition.value.expression
      description = condition.value.description
    }
  }
}

# What the account may do. google_project_iam_member adds the account to one role on the project and
# leaves every other grant on the project alone.
resource "google_project_iam_member" "this" {
  for_each = local.project_roles

  project = coalesce(each.value.project, var.project, google_service_account.this[each.value.account_id].project)
  role    = each.value.role
  member  = google_service_account.this[each.value.account_id].member

  dynamic "condition" {
    for_each = each.value.condition == null ? [] : [each.value.condition]

    content {
      title       = condition.value.title
      expression  = condition.value.expression
      description = condition.value.description
    }
  }
}
