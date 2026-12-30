output "deployer_email" {
  description = "Email address of the account the pipeline deploys with."
  value       = module.deployer.emails[local.deployer_id]
}

output "emails" {
  description = "Map of account id to the account's email address."
  value       = module.service_account.emails
}

output "members" {
  description = "Map of account id to the account as an IAM member."
  value       = module.service_account.members
}

output "project_roles" {
  description = "Map of \"account|grant\" to the role the account holds on the project."
  value       = { for k, v in module.service_account.project_iam_members : k => v.role }
}

output "who_may_use" {
  description = "Map of \"account|grant\" to the role given on the account."
  value       = { for k, v in module.service_account.service_account_iam_members : k => v.role }
}
