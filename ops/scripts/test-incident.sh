#!/usr/bin/env bash
# ÉTAPE 6 — Teste la chaîne CloudWatch -> SNS -> Lambda -> DynamoDB + S3 SANS surcharger les nœuds :
# on force l'état ALARM de l'alarme (le résultat est identique à un vrai dépassement de 75 % de CPU).
set -euo pipefail
cd "$(dirname "$0")/../.."
REGION="${AWS_REGION:-us-east-1}"
ALARM=$(terraform -chdir=infra output -raw cpu_alarm_name)
BUCKET=$(terraform -chdir=infra output -raw reports_bucket)

aws cloudwatch set-alarm-state --region "$REGION" --alarm-name "$ALARM" \
  --state-value ALARM --state-reason "Test manuel : CPU des noeuds > 75 %"
echo "Alarme forcée. Attente de la Lambda (15 s)..."; sleep 15

echo "--- Incidents dans DynamoDB :"
aws dynamodb scan --region "$REGION" --table-name shopops-incidents --max-items 5 \
  --query 'Items[].{id:id.S,alarme:alarm_name.S,date:received_at.S}' --output table
echo "--- Rapports dans S3 :"
aws s3 ls "s3://$BUCKET/incidents/" --recursive
