# check blocks run after every plan and apply and emit a warning (without blocking) when an
# invariant is violated. They are the place to enforce module-wide consistency.

# The module does nothing without at least one service account.
check "has_service_accounts" {
  assert {
    condition     = length(var.service_accounts) > 0
    error_message = "No service_accounts were supplied, so this module creates nothing."
  }
}

# A member should be one identity, or a set narrowed by an attribute or a group. Warn on a whole pool.
check "iam_members_name_who" {
  assert {
    condition     = alltrue([for grant in values(local.iam_members) : !endswith(grant.member, "/*")])
    error_message = "An iam_members member ends in /*, which is every identity in the pool. With GitHub or another shared issuer that can be every customer of it, unless the pool's provider has an attribute condition. Name a subject, a group or an attribute value."
  }
}

# Google asks for the most limited role that does the job; warn on a basic role.
check "project_roles_are_not_basic" {
  assert {
    condition     = alltrue([for grant in values(local.project_roles) : !contains(local.basic_roles, grant.role)])
    error_message = "A project_roles entry is a basic role (owner, editor, viewer, admin, writer or reader), which reaches every service in the project. Give the account the predefined or custom roles its job needs."
  }
}

# A role that lets its holder act as a service account belongs on that account, not on the project.
check "project_roles_do_not_act_as_every_account" {
  assert {
    condition     = alltrue([for grant in values(local.project_roles) : !contains(local.act_as_roles, grant.role)])
    error_message = "A project_roles entry lets the account act as every service account in the project, including ones made later with more access than it has. Grant the role on the one account it needs, with that account's iam_members."
  }
}
