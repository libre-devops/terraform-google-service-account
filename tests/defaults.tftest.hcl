# Plan-time tests for the module. The google provider is mocked, so no credentials and no cloud
# calls are needed:
#   terraform init -backend=false && terraform test

# The provider checks the shape of an account's name and of a member, so the mocked account is
# given values of the right shape in place of random ones. They are used by the one run that applies.
mock_provider "google" {
  mock_resource "google_service_account" {
    defaults = {
      email  = "sa-ldo-euw2-tst-001@my-project.iam.gserviceaccount.com"
      member = "serviceAccount:sa-ldo-euw2-tst-001@my-project.iam.gserviceaccount.com"
      name   = "projects/my-project/serviceAccounts/sa-ldo-euw2-tst-001@my-project.iam.gserviceaccount.com"
    }
  }
}

variables {
  project = "my-project"
  service_accounts = {
    "sa-ldo-euw2-tst-001" = {}
  }
}

run "secure_defaults" {
  command = plan

  assert {
    condition     = length(google_service_account_iam_member.this) == 0
    error_message = "Nobody should be able to act as an account by default."
  }

  assert {
    condition     = length(google_project_iam_member.this) == 0
    error_message = "An account should hold no role by default."
  }

  assert {
    condition     = google_service_account.this["sa-ldo-euw2-tst-001"].disabled == false
    error_message = "An account should be enabled by default."
  }

  assert {
    condition = (
      google_service_account.this["sa-ldo-euw2-tst-001"].display_name == null &&
      google_service_account.this["sa-ldo-euw2-tst-001"].description == null &&
      google_service_account.this["sa-ldo-euw2-tst-001"].create_ignore_already_exists == null
    )
    error_message = "An argument nobody asked for should not be written."
  }
}

run "names_the_account_after_its_key" {
  command = plan

  assert {
    condition     = google_service_account.this["sa-ldo-euw2-tst-001"].account_id == "sa-ldo-euw2-tst-001"
    error_message = "The map key should become the account id."
  }

  assert {
    condition     = google_service_account.this["sa-ldo-euw2-tst-001"].project == "my-project"
    error_message = "The account should be created in the project given."
  }

  assert {
    condition     = keys(output.emails) == ["sa-ldo-euw2-tst-001"] && keys(output.members) == ["sa-ldo-euw2-tst-001"]
    error_message = "The outputs should be keyed by account id."
  }
}

run "leaves_the_project_to_the_provider_when_none_is_given" {
  command = plan

  variables {
    project = null
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        project_roles = { logs = { role = "roles/logging.logWriter" } }
      }
    }
  }

  assert {
    condition     = length(google_project_iam_member.this) == 1
    error_message = "A role should still be granted when the project is left to the provider."
  }
}

run "says_what_the_account_is_for" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        display_name = "Example application"
        description  = "Runs the example application. Owner: platform@example.com."
      }
    }
  }

  assert {
    condition = (
      google_service_account.this["sa-ldo-euw2-tst-001"].display_name == "Example application" &&
      google_service_account.this["sa-ldo-euw2-tst-001"].description == "Runs the example application. Owner: platform@example.com."
    )
    error_message = "display_name and description should be the ones given."
  }
}

run "sets_the_rest_as_given" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        disabled                     = true
        create_ignore_already_exists = true
        deletion_policy              = "PREVENT"
        timeouts                     = { create = "10m" }
      }
    }
  }

  assert {
    condition     = google_service_account.this["sa-ldo-euw2-tst-001"].disabled == true
    error_message = "disabled should be the one given."
  }

  assert {
    condition = (
      google_service_account.this["sa-ldo-euw2-tst-001"].create_ignore_already_exists == true &&
      google_service_account.this["sa-ldo-euw2-tst-001"].deletion_policy == "PREVENT" &&
      google_service_account.this["sa-ldo-euw2-tst-001"].timeouts.create == "10m"
    )
    error_message = "create_ignore_already_exists, deletion_policy and timeouts should be the ones given."
  }
}

run "refuses_a_deletion_policy_the_provider_does_not_have" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = { deletion_policy = "KEEP" }
    }
  }

  expect_failures = [var.service_accounts]
}

run "grants_who_may_use_the_account" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        iam_members = {
          github = {
            role   = "roles/iam.workloadIdentityUser"
            member = "principalSet://iam.googleapis.com/projects/123456789012/locations/global/workloadIdentityPools/wip-example/attribute.repository/example-org/example-repo"
          }
          deployer = {
            role   = "roles/iam.serviceAccountUser"
            member = "serviceAccount:sa-ldo-euw2-tst-dep@my-project.iam.gserviceaccount.com"
          }
        }
      }
      "sa-ldo-euw2-tst-002" = {}
    }
  }

  assert {
    condition     = toset(keys(google_service_account_iam_member.this)) == toset(["sa-ldo-euw2-tst-001|github", "sa-ldo-euw2-tst-001|deployer"])
    error_message = "There should be one grant per iam_members entry, keyed account|grant."
  }

  assert {
    condition = (
      google_service_account_iam_member.this["sa-ldo-euw2-tst-001|github"].role == "roles/iam.workloadIdentityUser" &&
      google_service_account_iam_member.this["sa-ldo-euw2-tst-001|github"].member == "principalSet://iam.googleapis.com/projects/123456789012/locations/global/workloadIdentityPools/wip-example/attribute.repository/example-org/example-repo"
    )
    error_message = "The grant should carry the role and the member given."
  }

  assert {
    condition     = length(google_service_account_iam_member.this["sa-ldo-euw2-tst-001|github"].condition) == 0
    error_message = "A condition nobody asked for should not be written."
  }

  assert {
    condition     = length(google_project_iam_member.this) == 0
    error_message = "Saying who may use an account should give the account no role."
  }
}

run "puts_a_condition_on_who_may_use_the_account" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        iam_members = {
          contractor = {
            role   = "roles/iam.serviceAccountTokenCreator"
            member = "user:jane@example.com"
            condition = {
              title       = "until_the_end_of_2030"
              description = "Access for the length of the contract."
              expression  = "request.time < timestamp(\"2031-01-01T00:00:00Z\")"
            }
          }
        }
      }
    }
  }

  assert {
    condition = (
      google_service_account_iam_member.this["sa-ldo-euw2-tst-001|contractor"].condition[0].title == "until_the_end_of_2030" &&
      google_service_account_iam_member.this["sa-ldo-euw2-tst-001|contractor"].condition[0].description == "Access for the length of the contract." &&
      google_service_account_iam_member.this["sa-ldo-euw2-tst-001|contractor"].condition[0].expression == "request.time < timestamp(\"2031-01-01T00:00:00Z\")"
    )
    error_message = "The condition should be the one given."
  }
}

run "refuses_everybody_on_the_internet" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        iam_members = { anyone = { role = "roles/iam.serviceAccountTokenCreator", member = "allUsers" } }
      }
    }
  }

  expect_failures = [var.service_accounts]
}

run "refuses_everybody_with_a_google_account_however_it_is_written" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        iam_members = { anyone = { role = "roles/iam.serviceAccountUser", member = "AllAuthenticatedUsers" } }
      }
    }
  }

  expect_failures = [var.service_accounts]
}

run "refuses_a_member_that_is_empty" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        iam_members = { nobody = { role = "roles/iam.serviceAccountUser", member = " " } }
      }
    }
  }

  expect_failures = [var.service_accounts]
}

run "warns_when_a_whole_pool_may_use_the_account" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        iam_members = {
          pool = {
            role   = "roles/iam.workloadIdentityUser"
            member = "principalSet://iam.googleapis.com/projects/123456789012/locations/global/workloadIdentityPools/wip-example/*"
          }
        }
      }
    }
  }

  expect_failures = [check.iam_members_name_who]
}

run "refuses_the_same_grant_on_an_account_twice" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        iam_members = {
          first  = { role = "roles/iam.serviceAccountUser", member = "user:jane@example.com" }
          second = { role = "roles/iam.serviceAccountUser", member = "user:jane@example.com" }
        }
      }
    }
  }

  expect_failures = [var.service_accounts]
}

run "takes_the_same_member_in_two_roles" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        iam_members = {
          attach      = { role = "roles/iam.serviceAccountUser", member = "user:jane@example.com" }
          impersonate = { role = "roles/iam.serviceAccountTokenCreator", member = "user:jane@example.com" }
        }
      }
    }
  }

  assert {
    condition     = length(google_service_account_iam_member.this) == 2
    error_message = "One member should be able to hold two roles on an account."
  }
}

run "grants_the_account_roles_on_its_project" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        project_roles = {
          logs    = { role = "roles/logging.logWriter" }
          metrics = { role = "roles/monitoring.metricWriter" }
        }
      }
      "sa-ldo-euw2-tst-002" = {
        project_roles = { logs = { role = "roles/logging.logWriter" } }
      }
    }
  }

  assert {
    condition     = toset(keys(google_project_iam_member.this)) == toset(["sa-ldo-euw2-tst-001|logs", "sa-ldo-euw2-tst-001|metrics", "sa-ldo-euw2-tst-002|logs"])
    error_message = "There should be one grant per project_roles entry, keyed account|grant."
  }

  assert {
    condition = (
      google_project_iam_member.this["sa-ldo-euw2-tst-001|logs"].role == "roles/logging.logWriter" &&
      google_project_iam_member.this["sa-ldo-euw2-tst-001|logs"].project == "my-project"
    )
    error_message = "The role should be granted on the account's own project when no other is named."
  }

  assert {
    condition     = length(google_project_iam_member.this["sa-ldo-euw2-tst-001|logs"].condition) == 0
    error_message = "A condition nobody asked for should not be written."
  }

  assert {
    condition     = length(google_service_account_iam_member.this) == 0
    error_message = "Giving an account a role should let nobody act as it."
  }
}

run "grants_a_role_on_another_project_with_a_condition" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        project_roles = {
          reports = {
            role    = "roles/storage.objectViewer"
            project = "my-other-project"
            condition = {
              title      = "report_buckets_only"
              expression = "resource.name.startsWith(\"projects/_/buckets/bkt-ldo-euw2-tst-reports\")"
            }
          }
          custom = { role = "projects/my-project/roles/exampleReader" }
        }
      }
    }
  }

  assert {
    condition     = google_project_iam_member.this["sa-ldo-euw2-tst-001|reports"].project == "my-other-project"
    error_message = "A grant's own project should replace the account's."
  }

  assert {
    condition = (
      google_project_iam_member.this["sa-ldo-euw2-tst-001|reports"].condition[0].title == "report_buckets_only" &&
      google_project_iam_member.this["sa-ldo-euw2-tst-001|reports"].condition[0].expression == "resource.name.startsWith(\"projects/_/buckets/bkt-ldo-euw2-tst-reports\")" &&
      google_project_iam_member.this["sa-ldo-euw2-tst-001|reports"].condition[0].description == null
    )
    error_message = "The condition should be the one given."
  }

  assert {
    condition     = google_project_iam_member.this["sa-ldo-euw2-tst-001|custom"].role == "projects/my-project/roles/exampleReader"
    error_message = "A custom role should be taken as written."
  }
}

run "warns_on_a_basic_role" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        project_roles = { everything = { role = "roles/editor" } }
      }
    }
  }

  expect_failures = [check.project_roles_are_not_basic]
}

run "warns_on_one_of_the_newer_basic_roles" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        project_roles = { everything = { role = "roles/writer" } }
      }
    }
  }

  expect_failures = [check.project_roles_are_not_basic]
}

run "warns_when_the_account_could_act_as_every_account_in_the_project" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        project_roles = { tokens = { role = "roles/iam.serviceAccountTokenCreator" } }
      }
    }
  }

  expect_failures = [check.project_roles_do_not_act_as_every_account]
}

run "refuses_a_condition_on_a_legacy_basic_role" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        project_roles = {
          everything = {
            role      = "roles/viewer"
            condition = { title = "office_hours", expression = "request.time.getHours(\"Europe/London\") < 18" }
          }
        }
      }
    }
  }

  expect_failures = [var.service_accounts]
}

run "refuses_a_role_that_is_not_written_in_full" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        project_roles = { logs = { role = "logging.logWriter" } }
      }
    }
  }

  expect_failures = [var.service_accounts]
}

run "refuses_the_same_role_on_a_project_twice" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        project_roles = {
          first  = { role = "roles/logging.logWriter" }
          second = { role = "roles/logging.logWriter" }
        }
      }
    }
  }

  expect_failures = [var.service_accounts]
}

run "takes_one_role_on_two_projects" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        project_roles = {
          here  = { role = "roles/logging.logWriter" }
          there = { role = "roles/logging.logWriter", project = "my-other-project" }
        }
      }
    }
  }

  assert {
    condition     = length(google_project_iam_member.this) == 2
    error_message = "One role should be grantable on two projects."
  }
}

run "takes_the_shortest_and_the_longest_id" {
  command = plan

  variables {
    service_accounts = {
      "sa-001"                         = {}
      "sa-ldo-euw2-tst-application-01" = {}
    }
  }

  assert {
    condition     = length(google_service_account.this) == 2
    error_message = "An id of 6 characters and one of 30 should both be taken."
  }
}

run "refuses_an_id_that_is_too_short" {
  command = plan

  variables {
    service_accounts = {
      "sa-01" = {}
    }
  }

  expect_failures = [var.service_accounts]
}

run "refuses_an_id_that_is_too_long" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-application-001" = {}
    }
  }

  expect_failures = [var.service_accounts]
}

run "refuses_an_id_in_upper_case" {
  command = plan

  variables {
    service_accounts = {
      "SA-LDO-EUW2-TST-001" = {}
    }
  }

  expect_failures = [var.service_accounts]
}

run "refuses_an_id_that_starts_with_a_digit" {
  command = plan

  variables {
    service_accounts = {
      "001-sa-ldo-euw2-tst" = {}
    }
  }

  expect_failures = [var.service_accounts]
}

run "refuses_an_id_that_ends_in_a_hyphen" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-" = {}
    }
  }

  expect_failures = [var.service_accounts]
}

run "takes_a_display_name_of_100_bytes" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = { display_name = join("", [for i in range(100) : "a"]) }
    }
  }

  assert {
    condition     = length(google_service_account.this["sa-ldo-euw2-tst-001"].display_name) == 100
    error_message = "A display name of exactly 100 bytes should be taken."
  }
}

run "refuses_a_display_name_that_is_too_long" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = { display_name = join("", [for i in range(101) : "a"]) }
    }
  }

  expect_failures = [var.service_accounts]
}

# 51 characters, and 102 bytes: Google counts the bytes.
run "counts_a_display_name_in_bytes" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = { display_name = join("", [for i in range(51) : "é"]) }
    }
  }

  expect_failures = [var.service_accounts]
}

run "refuses_a_description_that_is_too_long" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = { description = join("", [for i in range(257) : "a"]) }
    }
  }

  expect_failures = [var.service_accounts]
}

run "takes_a_description_of_256_bytes" {
  command = plan

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = { description = join("", [for i in range(256) : "a"]) }
    }
  }

  assert {
    condition     = length(google_service_account.this["sa-ldo-euw2-tst-001"].description) == 256
    error_message = "A description of exactly 256 bytes should be taken."
  }
}

run "warns_when_there_is_nothing_to_build" {
  command = plan

  variables {
    service_accounts = {}
  }

  expect_failures = [check.has_service_accounts]
}

# An apply against the mocked provider, so that the outputs have values to read. Both accounts get
# the same mocked name and member, which is enough to show that a grant reads them from its account.
run "hands_each_account_on_by_id" {
  command = apply

  variables {
    service_accounts = {
      "sa-ldo-euw2-tst-001" = {
        iam_members   = { deployer = { role = "roles/iam.serviceAccountUser", member = "user:jane@example.com" } }
        project_roles = { logs = { role = "roles/logging.logWriter" } }
      }
      "sa-ldo-euw2-tst-002" = {}
    }
  }

  assert {
    condition = alltrue([
      for value in [output.emails, output.ids, output.members, output.names, output.service_accounts, output.unique_ids] :
      toset(keys(value)) == toset(["sa-ldo-euw2-tst-001", "sa-ldo-euw2-tst-002"])
    ])
    error_message = "Every output about the accounts should be keyed by account id."
  }

  assert {
    condition     = keys(output.service_account_iam_members) == ["sa-ldo-euw2-tst-001|deployer"] && keys(output.project_iam_members) == ["sa-ldo-euw2-tst-001|logs"]
    error_message = "The grant outputs should be keyed account|grant."
  }

  assert {
    condition = (
      google_service_account_iam_member.this["sa-ldo-euw2-tst-001|deployer"].service_account_id == google_service_account.this["sa-ldo-euw2-tst-001"].name &&
      google_project_iam_member.this["sa-ldo-euw2-tst-001|logs"].member == google_service_account.this["sa-ldo-euw2-tst-001"].member
    )
    error_message = "A grant on an account should name that account, and a role should go to that account."
  }
}
