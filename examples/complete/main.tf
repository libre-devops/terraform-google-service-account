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
