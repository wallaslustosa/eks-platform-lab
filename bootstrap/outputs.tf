output "state_bucket" {
  value = aws_s3_bucket.state.bucket
}

output "github_actions_role_arn" {
  description = "Cadastre como variável AWS_ROLE_ARN no repositório do GitHub"
  value       = aws_iam_role.github_actions.arn
}

output "account_id" {
  value = local.account_id
}
