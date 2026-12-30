# Every output that hands an account to another resource waits for the account's grants as well as
# for the account, so nothing uses an account before it holds its roles and before those named in
# iam_members may act as it. For an account with no grants there is nothing to wait for.
output "emails" {
  description = "Map of account id to the account's email address, which is what a resource takes to have the account attached to it."
  value       = { for k, v in google_service_account.this : k => v.email }
  depends_on  = [google_service_account_iam_member.this, google_project_iam_member.this]
}

output "ids" {
  description = "Map of account id to the account's id, in the form projects/PROJECT/serviceAccounts/EMAIL."
  value       = { for k, v in google_service_account.this : k => v.id }
  depends_on  = [google_service_account_iam_member.this, google_project_iam_member.this]
}

output "members" {
  description = "Map of account id to the account as an IAM member (serviceAccount:EMAIL), which is what a grant on a bucket, a secret or any other resource takes."
  value       = { for k, v in google_service_account.this : k => v.member }
  depends_on  = [google_service_account_iam_member.this, google_project_iam_member.this]
}

output "names" {
  description = "Map of account id to the account's fully-qualified name, which is what the service account IAM resources take as service_account_id."
  value       = { for k, v in google_service_account.this : k => v.name }
  depends_on  = [google_service_account_iam_member.this, google_project_iam_member.this]
}

output "project_iam_members" {
  description = "The full google_project_iam_member resources, keyed \"account|grant\": the roles the accounts hold on a project."
  value       = google_project_iam_member.this
}

output "service_account_iam_members" {
  description = "The full google_service_account_iam_member resources, keyed \"account|grant\": who may use the accounts."
  value       = google_service_account_iam_member.this
}

output "service_accounts" {
  description = "The full google_service_account resources, keyed by account id."
  value       = google_service_account.this
  depends_on  = [google_service_account_iam_member.this, google_project_iam_member.this]
}

output "unique_ids" {
  description = "Map of account id to the account's unique numeric id. Google grants roles to this id, not to the email address, so an account that is deleted and made again under the same id is a different identity."
  value       = { for k, v in google_service_account.this : k => v.unique_id }
}
