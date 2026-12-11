#!/usr/bin/env bash
# ÉTAPE 1 — À lancer UNE SEULE FOIS (ces ressources sont quasi gratuites : on les garde entre les sessions).
# Crée le bucket S3 + la table DynamoDB qui stockent l'état Terraform, et génère infra/backend.hcl.
# Usage : ./ops/scripts/00-bootstrap-backend.sh [email-pour-alerte-budget]
set -euo pipefail

REGION="${AWS_REGION:-us-east-1}"
cd "$(dirname "$0")/../.."

echo "==> Vérification de LabRole"
aws iam get-role --role-name LabRole --query 'Role.Arn' --output text

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
BUCKET="shopops-tfstate-${ACCOUNT_ID}"   # le nom d'un bucket S3 doit être unique mondialement
LOCK_TABLE="shopops-tf-lock"

echo "==> Bucket d'état : ${BUCKET}"
if aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then
  echo "    existe déjà"
else
  aws s3api create-bucket --bucket "$BUCKET" --region "$REGION"   # us-east-1 : pas de LocationConstraint
  aws s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled
  aws s3api put-public-access-block --bucket "$BUCKET" \
    --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
fi

echo "==> Table de verrou : ${LOCK_TABLE}"
if aws dynamodb describe-table --table-name "$LOCK_TABLE" --region "$REGION" >/dev/null 2>&1; then
  echo "    existe déjà"
else
  aws dynamodb create-table --table-name "$LOCK_TABLE" --region "$REGION" \
    --attribute-definitions AttributeName=LockID,AttributeType=S \
    --key-schema AttributeName=LockID,KeyType=HASH \
    --billing-mode PAY_PER_REQUEST >/dev/null
fi

cat > infra/backend.hcl <<HCL
bucket         = "${BUCKET}"
key            = "shopops/terraform.tfstate"
region         = "${REGION}"
dynamodb_table = "${LOCK_TABLE}"
encrypt        = true
HCL
echo "==> infra/backend.hcl généré"

# Alerte de budget (peut être interdite dans le Learner Lab : ce n'est pas bloquant)
if [[ -n "${1:-}" ]]; then
  echo "==> Budget d'alerte 10 \$ -> $1"
  aws budgets create-budget --account-id "$ACCOUNT_ID" \
    --budget '{"BudgetName":"shopops-10usd","BudgetLimit":{"Amount":"10","Unit":"USD"},"TimeUnit":"MONTHLY","BudgetType":"COST"}' \
    --notifications-with-subscribers "[{\"Notification\":{\"NotificationType\":\"ACTUAL\",\"ComparisonOperator\":\"GREATER_THAN\",\"Threshold\":80,\"ThresholdType\":\"PERCENTAGE\"},\"Subscribers\":[{\"SubscriptionType\":\"EMAIL\",\"Address\":\"$1\"}]}]" \
    || echo "    (AWS Budgets non autorisé dans ce Lab : surveillez le compteur de crédit en haut de la page du Lab)"
fi
echo "Terminé."
