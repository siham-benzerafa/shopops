# Chaîne de remédiation : alarme CloudWatch -> SNS -> Lambda -> DynamoDB (incidents) + S3 (rapport JSON)

data "archive_file" "lambda" {
  type        = "zip"
  source_file = "${path.module}/lambda/incident_handler.py"
  output_path = "${path.module}/incident_handler.zip"
}

resource "aws_sns_topic" "alerts" {
  name = "shopops-alerts"
}

resource "aws_lambda_function" "incident" {
  function_name    = "shopops-incident-handler"
  role             = data.aws_iam_role.lab.arn # LabRole : pas de création de rôle possible
  runtime          = "python3.12"
  handler          = "incident_handler.handler"
  filename         = data.archive_file.lambda.output_path
  source_code_hash = data.archive_file.lambda.output_base64sha256
  timeout          = 30

  environment {
    variables = {
      INCIDENTS_TABLE = aws_dynamodb_table.incidents.name
      REPORTS_BUCKET  = aws_s3_bucket.reports.bucket
    }
  }
}

resource "aws_lambda_permission" "from_sns" {
  statement_id  = "AllowSNSInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.incident.function_name
  principal     = "sns.amazonaws.com"
  source_arn    = aws_sns_topic.alerts.arn
}

resource "aws_sns_topic_subscription" "lambda" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "lambda"
  endpoint  = aws_lambda_function.incident.arn

  depends_on = [aws_lambda_permission.from_sns]
}

# CPU moyen des nœuds EKS (agrégé par groupe d'autoscaling) > 75 %
resource "aws_cloudwatch_metric_alarm" "nodes_cpu_high" {
  alarm_name          = "shopops-nodes-cpu-high"
  alarm_description   = "CPU moyen des noeuds EKS superieur au seuil"
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = 300
  evaluation_periods  = 1
  threshold           = var.cpu_alarm_threshold
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"

  dimensions = {
    AutoScalingGroupName = aws_eks_node_group.workers.resources[0].autoscaling_groups[0].name
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
}
