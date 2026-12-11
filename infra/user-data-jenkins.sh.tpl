#!/bin/bash
# Installation automatique de Jenkins + Docker + Trivy + kubectl (Amazon Linux 2023)
# Journal : /var/log/shopops-userdata.log
set -euxo pipefail
exec > >(tee /var/log/shopops-userdata.log) 2>&1

# 1) Swap de 2 Go : t3.small n'a que 2 Go de RAM, un build Maven + Jenkins en demandent plus
fallocate -l 2G /swapfile
chmod 600 /swapfile
mkswap /swapfile
swapon /swapfile
echo '/swapfile none swap sw 0 0' >> /etc/fstab

# 2) Paquets de base + Docker (aws-cli v2 est déjà présent sur AL2023)
dnf install -y docker git java-21-amazon-corretto-headless fontconfig
systemctl enable --now docker

# 3) kubectl (même version mineure que le cluster)
curl -fsSL -o /usr/local/bin/kubectl "https://dl.k8s.io/release/v${k8s_version}.0/bin/linux/amd64/kubectl"
chmod +x /usr/local/bin/kubectl

# 4) Trivy (scanner de vulnérabilités)
TRIVY_VERSION=0.58.1
dnf install -y "https://github.com/aquasecurity/trivy/releases/download/v$${TRIVY_VERSION}/trivy_$${TRIVY_VERSION}_Linux-64bit.rpm"

# 5) Jenkins (dépôt officiel LTS)
curl -fsSL -o /etc/yum.repos.d/jenkins.repo https://pkg.jenkins.io/redhat-stable/jenkins.repo
rpm --import https://pkg.jenkins.io/redhat-stable/jenkins.io-2023.key
dnf install -y jenkins

# Jenkins doit pouvoir parler à Docker
usermod -aG docker jenkins

# Limiter la mémoire de la JVM Jenkins (on partage 2 Go avec Docker)
mkdir -p /etc/systemd/system/jenkins.service.d
cat > /etc/systemd/system/jenkins.service.d/override.conf <<'OVERRIDE'
[Service]
Environment="JAVA_OPTS=-Djava.awt.headless=true -Xmx768m"
OVERRIDE
systemctl daemon-reload
systemctl enable --now jenkins

echo "=== Installation terminée ==="
