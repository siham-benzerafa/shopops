output "cluster_name" {
  value = aws_eks_cluster.shopops.name
}

output "kubeconfig_command" {
  value = "aws eks update-kubeconfig --name ${aws_eks_cluster.shopops.name} --region ${var.region}"
}

output "ecr_registry" {
  value = "${data.aws_caller_identity.me.account_id}.dkr.ecr.${var.region}.amazonaws.com"
}

output "jenkins_url" {
  value = "http://${aws_instance.jenkins.public_ip}:8080"
}

output "jenkins_webhook_url" {
  description = "A coller dans GitHub > Settings > Webhooks"
  value       = "http://${aws_instance.jenkins.public_ip}:8080/github-webhook/"
}

output "jenkins_ssh" {
  value = "ssh -i labsuser.pem ec2-user@${aws_instance.jenkins.public_ip}"
}

output "carts_table" {
  value = aws_dynamodb_table.carts.name
}

output "incidents_table" {
  value = aws_dynamodb_table.incidents.name
}

output "reports_bucket" {
  value = aws_s3_bucket.reports.bucket
}

output "cpu_alarm_name" {
  value = aws_cloudwatch_metric_alarm.nodes_cpu_high.alarm_name
}
