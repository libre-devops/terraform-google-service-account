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
