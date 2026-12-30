policytest {
  targets = ["service_account.policy.hcl"]
}

# What the module builds for an iam_members entry: one identity from a workload identity pool, named
# by an attribute value.
resource "google_service_account_iam_member" "module_workload_identity_user" {
  attrs = {
    role   = "roles/iam.workloadIdentityUser"
    member = "principalSet://iam.googleapis.com/projects/123456789012/locations/global/workloadIdentityPools/wip-example/attribute.repository/example-org/example-repo"
  }
}

# A person who may impersonate the account.
resource "google_service_account_iam_member" "one_user_impersonates" {
  attrs = {
    role   = "roles/iam.serviceAccountTokenCreator"
    member = "user:jane@example.com"
  }
}

# A single subject in a pool.
resource "google_service_account_iam_member" "one_subject_in_a_pool" {
  attrs = {
    role   = "roles/iam.workloadIdentityUser"
    member = "principal://iam.googleapis.com/projects/123456789012/locations/global/workloadIdentityPools/wip-example/subject/repo:example-org/example-repo:ref:refs/heads/main"
  }
}

resource "google_service_account_iam_member" "all_users" {
  expect_failure = true
  attrs = {
    role   = "roles/iam.serviceAccountTokenCreator"
    member = "allUsers"
  }
}

resource "google_service_account_iam_member" "all_authenticated_users" {
  expect_failure = true
  attrs = {
    role   = "roles/iam.serviceAccountTokenCreator"
    member = "allAuthenticatedUsers"
  }
}

# Every identity in a workload identity pool.
resource "google_service_account_iam_member" "whole_workload_identity_pool" {
  expect_failure = true
  attrs = {
    role   = "roles/iam.workloadIdentityUser"
    member = "principalSet://iam.googleapis.com/projects/123456789012/locations/global/workloadIdentityPools/wip-example/*"
  }
}

# Every identity in a workforce identity pool.
resource "google_service_account_iam_member" "whole_workforce_identity_pool" {
  expect_failure = true
  attrs = {
    role   = "roles/iam.serviceAccountTokenCreator"
    member = "principalSet://iam.googleapis.com/locations/global/workforcePools/wfp-example/*"
  }
}

# What the module builds for a project_roles entry: a narrow role for the account.
resource "google_project_iam_member" "module_narrow_role" {
  attrs = {
    role   = "roles/logging.logWriter"
    member = "serviceAccount:sa-ldo-euw2-tst-001@my-project.iam.gserviceaccount.com"
  }
}

# A custom role is not a basic role.
resource "google_project_iam_member" "custom_role" {
  attrs = {
    role   = "projects/my-project/roles/exampleReader"
    member = "serviceAccount:sa-ldo-euw2-tst-001@my-project.iam.gserviceaccount.com"
  }
}

# A basic role given to a person is out of scope: the filter leaves it alone.
resource "google_project_iam_member" "owner_is_a_person" {
  attrs = {
    role   = "roles/owner"
    member = "user:jane@example.com"
  }
}

resource "google_project_iam_member" "service_account_is_owner" {
  expect_failure = true
  attrs = {
    role   = "roles/owner"
    member = "serviceAccount:sa-ldo-euw2-tst-001@my-project.iam.gserviceaccount.com"
  }
}

resource "google_project_iam_member" "service_account_is_editor" {
  expect_failure = true
  attrs = {
    role   = "roles/editor"
    member = "serviceAccount:sa-ldo-euw2-tst-001@my-project.iam.gserviceaccount.com"
  }
}

# The newer basic roles count as well.
resource "google_project_iam_member" "service_account_is_reader" {
  expect_failure = true
  attrs = {
    role   = "roles/reader"
    member = "serviceAccount:sa-ldo-euw2-tst-001@my-project.iam.gserviceaccount.com"
  }
}

# On a project, the account could impersonate every service account in it.
resource "google_project_iam_member" "token_creator_on_the_project" {
  expect_failure = true
  attrs = {
    role   = "roles/iam.serviceAccountTokenCreator"
    member = "serviceAccount:sa-ldo-euw2-tst-001@my-project.iam.gserviceaccount.com"
  }
}

# The same holds for a person: the rule is about the role, whoever holds it.
resource "google_project_iam_member" "service_account_user_on_the_project" {
  expect_failure = true
  attrs = {
    role   = "roles/iam.serviceAccountUser"
    member = "group:developers@example.com"
  }
}

resource "google_service_account_key" "any_key" {
  expect_failure = true
  attrs = {
    service_account_id = "projects/my-project/serviceAccounts/sa-ldo-euw2-tst-001@my-project.iam.gserviceaccount.com"
  }
}
