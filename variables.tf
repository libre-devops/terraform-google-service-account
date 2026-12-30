variable "project" {
  description = "Id of the project to create the service accounts in. Unset means the provider's project."
  type        = string
  default     = null
}

variable "service_accounts" {
  description = <<-EOT
    Service accounts to create, keyed by account id. The id is the first part of the account's
    email address (ID@PROJECT.iam.gserviceaccount.com), is unique in its project and can never
    be changed: 6 to 30 lower case letters, digits and hyphens, starting with a letter.

    Secure defaults: there is no input for a key, so the module cannot make a credential that has
    to be stored, rotated or leaked; an account holds no role until project_roles gives it one; and
    nobody can act as it until iam_members says who. Both are also how Google makes an account,
    and the module keeps them that way.

    display_name is what the console shows (100 bytes at most). description is where Google
    suggests putting what the account is for and who to ask about it (256 bytes at most).

    disabled = true turns the account off without deleting it, which is what Google suggests
    before deleting one you are unsure about. The provider cannot create an account that is
    already disabled: a new account is created enabled, and the next apply disables it.

    iam_members says who may use the account, keyed by a name of your choosing. Each one grants
    one role on the account itself to one member, and leaves every other grant on the account
    alone. roles/iam.workloadIdentityUser lets an identity from a workload identity pool act as
    the account, which is the keyless way in from GitHub Actions, another cloud or a cluster.
    roles/iam.serviceAccountTokenCreator lets a principal impersonate it with short-lived tokens.
    roles/iam.serviceAccountUser lets a principal attach it to a resource, such as a Cloud Run
    service. member takes any IAM principal (user:, group:, serviceAccount:, principal:// or
    principalSet://) except allUsers and allAuthenticatedUsers, which are refused: nobody on the
    internet should be able to act as a service account. A principalSet:// that ends in /* is
    every identity in a pool, and the plan warns about it.

    project_roles says what the account may do, keyed by a name of your choosing. Each one grants
    one role on a project to the account, and leaves every other grant on the project alone.
    project is the project that holds the role; unset means the account's own. The plan warns on a
    basic role (roles/owner, roles/editor, roles/viewer, roles/admin, roles/writer, roles/reader),
    and on a role that would let the account act as every service account in the project. A role
    on anything smaller than a project (a bucket, a secret, a key) is granted where that thing is
    built, with the members output.

    condition, on either kind of grant, is an IAM condition: a title, a Common Expression Language
    expression and an optional description. A legacy basic role (roles/owner, roles/editor,
    roles/viewer) cannot take one.

    create_ignore_already_exists = true takes over an account of the same id that already exists
    instead of failing. Terraform then manages, and on destroy deletes, an account it did not make.
    deletion_policy takes DELETE, PREVENT or ABANDON; unset uses the provider's default (DELETE).
    timeouts sets the create timeout; unset uses the provider's default.
  EOT
  type = map(object({
    display_name = optional(string)
    description  = optional(string)
    disabled     = optional(bool, false)

    iam_members = optional(map(object({
      role   = string
      member = string
      condition = optional(object({
        title       = string
        expression  = string
        description = optional(string)
      }))
    })), {})

    project_roles = optional(map(object({
      role    = string
      project = optional(string)
      condition = optional(object({
        title       = string
        expression  = string
        description = optional(string)
      }))
    })), {})

    create_ignore_already_exists = optional(bool)
    deletion_policy              = optional(string)

    timeouts = optional(object({
      create = optional(string)
    }), {})
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for id in keys(var.service_accounts) : can(regex("^[a-z][-a-z0-9]{4,28}[a-z0-9]$", id))])
    error_message = "Each account id must be 6 to 30 lower case letters, digits and hyphens, starting with a letter and ending with a letter or digit."
  }

  # Google counts bytes of UTF-8, not characters. Base64 writes 3 bytes as 4 characters and pads the
  # end with =, so the byte count is three quarters of the encoded length, less the padding.
  validation {
    condition = alltrue([
      for account in values(var.service_accounts) : account.display_name == null ? true : (
        length(base64encode(account.display_name)) * 3 / 4 - length(regexall("=", base64encode(account.display_name))) <= 100
      )
    ])
    error_message = "display_name must be 100 bytes of UTF-8 at most."
  }

  validation {
    condition = alltrue([
      for account in values(var.service_accounts) : account.description == null ? true : (
        length(base64encode(account.description)) * 3 / 4 - length(regexall("=", base64encode(account.description))) <= 256
      )
    ])
    error_message = "description must be 256 bytes of UTF-8 at most."
  }

  validation {
    condition     = alltrue([for account in values(var.service_accounts) : account.deletion_policy == null ? true : contains(["DELETE", "PREVENT", "ABANDON"], account.deletion_policy)])
    error_message = "deletion_policy must be DELETE, PREVENT or ABANDON."
  }

  validation {
    condition = alltrue(flatten([
      for account in values(var.service_accounts) : [
        for grant in concat(values(account.iam_members), values(account.project_roles)) : can(regex("^(roles|projects/[^/]+/roles|organizations/[^/]+/roles)/[^/]+$", grant.role))
      ]
    ]))
    error_message = "A role must be written in full: roles/<name> for a predefined role, or projects/<project>/roles/<name> or organizations/<id>/roles/<name> for a custom one."
  }

  validation {
    condition = alltrue(flatten([
      for account in values(var.service_accounts) : [
        for grant in values(account.iam_members) : !contains(["allusers", "allauthenticatedusers"], lower(grant.member))
      ]
    ]))
    error_message = "An iam_members member must not be allUsers or allAuthenticatedUsers: nobody on the internet should be able to act as a service account."
  }

  validation {
    condition = alltrue(flatten([
      for account in values(var.service_accounts) : [
        for grant in values(account.iam_members) : length(trimspace(grant.member)) > 0
      ]
    ]))
    error_message = "An iam_members member must not be empty."
  }

  validation {
    condition = alltrue(flatten([
      for account in values(var.service_accounts) : [
        for grant in values(account.project_roles) : grant.condition == null ? true : !contains(["roles/owner", "roles/editor", "roles/viewer"], grant.role)
      ]
    ]))
    error_message = "A project_roles entry with a condition cannot be roles/owner, roles/editor or roles/viewer: Google does not allow a condition on a legacy basic role."
  }

  validation {
    condition = alltrue([
      for account in values(var.service_accounts) : length(account.iam_members) == length(distinct([
        for grant in values(account.iam_members) : jsonencode([grant.role, grant.member, grant.condition])
      ]))
    ])
    error_message = "An account has two iam_members entries with the same role, member and condition. Google holds them as one grant, so write it once."
  }

  validation {
    condition = alltrue([
      for account in values(var.service_accounts) : length(account.project_roles) == length(distinct([
        for grant in values(account.project_roles) : jsonencode([grant.role, grant.project, grant.condition])
      ]))
    ])
    error_message = "An account has two project_roles entries with the same role, project and condition. Google holds them as one grant, so write it once."
  }
}
