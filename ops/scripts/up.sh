#!/usr/bin/env bash
# DÉBUT DE SESSION (sessions 2, 3, ... ) : recrée TOUTE l'infrastructure + l'application en une commande (~20 min).
set -euo pipefail
cd "$(dirname "$0")/../.."
REGION="${AWS_REGION:-us-east-1}"
CLUSTER="eks-shopops"

echo "==> Terraform"
terraform -chdir=infra init -input=false -backend-config=backend.hcl
terraform -chdir=infra apply -auto-approve

echo "==> kubeconfig"
aws eks update-kubeconfig --name "$CLUSTER" --region "$REGION"
kubectl wait --for=condition=Ready nodes --all --timeout=600s

echo "==> Namespaces, StorageClass gp3, droits Jenkins"
kubectl create namespace retail     --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f k8s/storageclass-gp3.yaml
kubectl apply -f k8s/rbac-jenkins.yaml

echo "==> Application (avec DynamoDB managé + sondes liveness)"
kubectl apply -k k8s/
kubectl -n retail wait --for=condition=available deployment --all --timeout=600s

echo
terraform -chdir=infra output
echo
echo "URL de la boutique (patientez 2-3 min pour le DNS du Load Balancer) :"
kubectl -n retail get svc ui -o jsonpath='http://{.status.loadBalancer.ingress[0].hostname}{"\n"}'
