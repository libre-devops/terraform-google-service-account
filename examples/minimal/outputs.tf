output "emails" {
  description = "Map of account id to the account's email address."
  value       = module.service_account.emails
}

output "members" {
  description = "Map of account id to the account as an IAM member."
  value       = module.service_account.members
}
