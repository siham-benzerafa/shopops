# Serveur Jenkins : EC2 + profil d'instance du Learner Lab (LabInstanceProfile = LabRole)
# => aucune clé AWS stockée nulle part.

data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

# Adresses IP des serveurs GitHub qui envoient les webhooks (liste officielle)
data "http" "github_meta" {
  url             = "https://api.github.com/meta"
  request_headers = { Accept = "application/json" }
}

locals {
  github_hooks_v4       = [for c in jsondecode(data.http.github_meta.response_body).hooks : c if !strcontains(c, ":")]
  jenkins_ingress_cidrs = distinct(concat([var.admin_cidr], local.github_hooks_v4))
}

resource "aws_security_group" "jenkins" {
  name        = "shopops-jenkins"
  description = "Jenkins : SSH et 8080 limites a l'admin + webhooks GitHub"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "Interface Jenkins (admin + webhooks GitHub)"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = local.jenkins_ingress_cidrs
  }

  ingress {
    description = "SSH (admin uniquement)"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "shopops-jenkins" }
}

resource "aws_instance" "jenkins" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.jenkins_instance_type
  subnet_id                   = aws_subnet.public[0].id
  vpc_security_group_ids      = [aws_security_group.jenkins.id]
  iam_instance_profile        = "LabInstanceProfile"
  key_name                    = var.key_name
  associate_public_ip_address = true

  user_data                   = templatefile("${path.module}/user-data-jenkins.sh.tpl", { k8s_version = var.k8s_version })
  user_data_replace_on_change = true

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_size = 20 # images Docker + cache Maven
    volume_type = "gp3"
  }

  tags = { Name = "shopops-jenkins" }
}
