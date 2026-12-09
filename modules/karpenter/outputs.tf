output "node_role_name" {
  value = aws_iam_role.node.name
}

output "controller_role_arn" {
  value = module.irsa.role_arn
}

output "interruption_queue" {
  value = aws_sqs_queue.interruption.name
}
