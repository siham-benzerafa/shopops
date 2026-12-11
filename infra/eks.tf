# Cluster EKS + 2 nœuds managés. Tout passe par LabRole (pas de création de rôle IAM possible).

data "aws_iam_role" "lab" {
  name = "LabRole"
}

resource "aws_eks_cluster" "shopops" {
  name     = var.cluster_name
  role_arn = data.aws_iam_role.lab.arn
  version  = var.k8s_version

  vpc_config {
    subnet_ids              = aws_subnet.public[*].id
    endpoint_public_access  = true
    endpoint_private_access = false
  }

  # Celui qui crée le cluster (vous, via le Learner Lab) devient administrateur Kubernetes.
  access_config {
    authentication_mode                         = "API_AND_CONFIG_MAP"
    bootstrap_cluster_creator_admin_permissions = true
  }

  # FinOps : ne JAMAIS basculer en "support étendu" (6x plus cher)
  upgrade_policy {
    support_type = "STANDARD"
  }

  depends_on = [aws_internet_gateway.igw]
}

# IMDS avec "hop limit = 2" : sans cela, les Pods (ex. le service cart) ne peuvent pas
# récupérer les identifiants temporaires de LabRole portés par la VM.
resource "aws_launch_template" "nodes" {
  name_prefix = "${var.cluster_name}-nodes-"

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }
}

resource "aws_eks_node_group" "workers" {
  cluster_name    = aws_eks_cluster.shopops.name
  node_group_name = "shopops-workers"
  node_role_arn   = data.aws_iam_role.lab.arn
  subnet_ids      = aws_subnet.public[*].id
  instance_types  = [var.node_instance_type]
  ami_type        = "AL2023_x86_64_STANDARD"
  capacity_type   = "ON_DEMAND"

  scaling_config {
    desired_size = 2
    min_size     = 1
    max_size     = 3
  }

  update_config {
    max_unavailable = 1
  }

  launch_template {
    id      = aws_launch_template.nodes.id
    version = aws_launch_template.nodes.latest_version
  }
}

# Add-on EBS CSI : permet à Kubernetes de créer des disques EBS (Prometheus/Grafana)
resource "aws_eks_addon" "ebs_csi" {
  cluster_name                = aws_eks_cluster.shopops.name
  addon_name                  = "aws-ebs-csi-driver"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  depends_on = [aws_eks_node_group.workers]
}

# metrics-server : INDISPENSABLE au HPA (étape 7) ; EKS ne l'installe pas par défaut
resource "aws_eks_addon" "metrics_server" {
  cluster_name                = aws_eks_cluster.shopops.name
  addon_name                  = "metrics-server"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  depends_on = [aws_eks_node_group.workers]
}
