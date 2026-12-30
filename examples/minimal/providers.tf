# The project comes from the environment (GOOGLE_PROJECT), which the terraform-gcp action sets in CI.
provider "google" {
  region = local.region
}
