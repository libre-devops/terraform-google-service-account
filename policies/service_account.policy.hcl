# The secure defaults of this module's service accounts. In an HCP Terraform or Terraform Enterprise policy
# set they check every resource of these types in a plan, whichever module or resource block it comes from.
policy {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 8.0.0, < 9.0.0"
    }
  }
}

resource_policy "google_service_account_iam_member" "service_account_member_not_public" {
  enforcement_level = "advisory"

  enforce {
    # A member that is the output of another resource is not known in the plan of a new one, and is
    # judged after the apply.
    condition     = attrs.member != null ? core::contains(["allusers", "allauthenticatedusers"], core::lower(attrs.member)) == false : false
    error_message = "Set member to a named principal, not allUsers or allAuthenticatedUsers, so that nobody on the internet can act as the service account."
  }
}

resource_policy "google_service_account_iam_member" "service_account_member_not_whole_pool" {
  enforcement_level = "advisory"

  enforce {
    # principalSet://.../* is every identity in a workload or workforce identity pool.
    condition     = attrs.member != null ? core::endswith(attrs.member, "/*") == false : false
    error_message = "Set member to a subject, a group or an attribute value in the pool, not to every identity in it (a principalSet that ends in /*). Ignore this for a pool whose provider lets in one workload only."
  }
}

resource_policy "google_project_iam_member" "service_account_role_not_basic" {
  enforcement_level = "advisory"

  # Which grants: those to a service account. A basic role given to a person is somebody else's rule.
  filter = attrs.member != null ? core::startswith(attrs.member, "serviceAccount:") : false

  enforce {
    condition     = attrs.role != null ? core::contains(["roles/owner", "roles/editor", "roles/viewer", "roles/admin", "roles/writer", "roles/reader"], attrs.role) == false : false
    error_message = "Set role to the predefined or custom roles the service account's job needs, not a basic role (owner, editor, viewer, admin, writer or reader), which reaches every service in the project."
  }
}

resource_policy "google_project_iam_member" "service_account_act_as_role_not_on_project" {
  enforcement_level = "advisory"

  enforce {
    # On a project these roles reach every service account in it, including ones made later.
    condition     = attrs.role != null ? core::contains(["roles/iam.serviceAccountUser", "roles/iam.serviceAccountTokenCreator", "roles/iam.serviceAccountOpenIdTokenCreator", "roles/iam.workloadIdentityUser"], attrs.role) == false : false
    error_message = "Grant a role that lets its holder act as a service account on the one account that is needed (google_service_account_iam_member, or this module's iam_members), not on the project, where it reaches every account."
  }
}

resource_policy "google_service_account_key" "service_account_key_not_created" {
  enforcement_level = "advisory"

  enforce {
    # A ban: there is no setting that makes a key safe to keep.
    condition     = false
    error_message = "Do not create a service account key. Reach the account with workload identity federation from outside Google Cloud, with impersonation for a person or another account, or by attaching it to the resource that runs the code. Ignore this only where the other side can take nothing but a key."
  }
}
