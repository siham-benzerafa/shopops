#!/usr/bin/env bash
# PROTOCOLE FINOPS — OBLIGATOIRE avant de fermer chaque session du Learner Lab.
# L'ordre est essentiel : Kubernetes a créé des ressources AWS (Load Balancer, disques EBS)
# que Terraform NE CONNAÎT PAS. Si on les laisse, elles bloquent la suppression du VPC
# et continuent d'être facturées.
set -uo pipefail
cd "$(dirname "$0")/../.."
REGION="${AWS_REGION:-us-east-1}"
CLUSTER="${CLUSTER:-eks-shopops}"
step() { echo -e "\n\033[1;34m== $*\033[0m"; }

VPC_ID=$(aws ec2 describe-vpcs --region "$REGION" --filters "Name=tag:Name,Values=shopops-vpc" \
  --query 'Vpcs[0].VpcId' --output text 2>/dev/null || true)
[[ "$VPC_ID" == "None" ]] && VPC_ID=""

if aws eks describe-cluster --name "$CLUSTER" --region "$REGION" >/dev/null 2>&1; then
  aws eks update-kubeconfig --name "$CLUSTER" --region "$REGION" >/dev/null

  step "1/5 Suppression des Services (=> suppression des Load Balancers AWS)"
  kubectl delete hpa --all -n retail --ignore-not-found --timeout=60s
  kubectl delete svc --all -n retail --ignore-not-found --timeout=180s

  step "2/5 Désinstallation de la supervision + suppression des disques (PVC)"
  helm uninstall monitoring -n monitoring 2>/dev/null || true
  kubectl delete pvc --all -n monitoring --ignore-not-found --timeout=180s
  kubectl delete svc --all -n monitoring --ignore-not-found --timeout=120s
else
  echo "Cluster $CLUSTER introuvable : étapes Kubernetes ignorées."
fi

step "3/5 Attente de la disparition des Load Balancers et des volumes EBS"
for i in $(seq 1 30); do
  LB=""
  if [[ -n "$VPC_ID" ]]; then
    LB="$(aws elb   describe-load-balancers --region "$REGION" --query "LoadBalancerDescriptions[?VPCId=='$VPC_ID'].LoadBalancerName" --output text 2>/dev/null)"
    LB="$LB $(aws elbv2 describe-load-balancers --region "$REGION" --query "LoadBalancers[?VpcId=='$VPC_ID'].LoadBalancerArn" --output text 2>/dev/null)"
  fi
  VOL="$(aws ec2 describe-volumes --region "$REGION" --filters "Name=tag-key,Values=kubernetes.io/created-for/pvc/name" --query 'Volumes[].VolumeId' --output text 2>/dev/null)"
  if [[ -z "${LB// /}" && -z "${VOL// /}" ]]; then echo "OK : plus de LB ni de volume Kubernetes"; break; fi
  echo "  ($i/30) encore présents -> LB:[${LB// /}] volumes:[${VOL// /}]"; sleep 10
done

step "4/5 terraform destroy (cluster, nœuds, Jenkins, VPC, ECR, DynamoDB, S3, Lambda...)"
terraform -chdir=infra init -input=false -backend-config=backend.hcl >/dev/null
if ! terraform -chdir=infra destroy -auto-approve; then
  echo "Premier destroy en échec (dépendances réseau en cours de libération) : nouvel essai dans 60 s"
  sleep 60
  terraform -chdir=infra destroy -auto-approve
fi

step "5/5 VÉRIFICATION — chaque ligne ci-dessous doit être vide"
echo "- Clusters EKS            :" $(aws eks list-clusters --region "$REGION" --query 'clusters' --output text)
echo "- Instances EC2 actives   :" $(aws ec2 describe-instances --region "$REGION" --filters Name=instance-state-name,Values=pending,running,stopping,stopped --query 'Reservations[].Instances[].InstanceId' --output text)
echo "- Load Balancers classic  :" $(aws elb describe-load-balancers --region "$REGION" --query 'LoadBalancerDescriptions[].LoadBalancerName' --output text)
echo "- Load Balancers v2       :" $(aws elbv2 describe-load-balancers --region "$REGION" --query 'LoadBalancers[].LoadBalancerArn' --output text)
echo "- Volumes EBS             :" $(aws ec2 describe-volumes --region "$REGION" --query 'Volumes[].VolumeId' --output text)
echo "- Adresses IP élastiques  :" $(aws ec2 describe-addresses --region "$REGION" --query 'Addresses[].PublicIp' --output text)
echo "- NAT Gateways            :" $(aws ec2 describe-nat-gateways --region "$REGION" --filter Name=state,Values=available,pending --query 'NatGateways[].NatGatewayId' --output text)
echo
echo "Conservés volontairement (quasi gratuits) : bucket + table DynamoDB de l'état Terraform."
echo "Pensez aussi à regarder le compteur de crédit du Learner Lab."
