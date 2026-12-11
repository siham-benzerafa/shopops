variable "region" {
  description = "Région AWS (le Learner Lab n'autorise que us-east-1 et us-west-2)"
  type        = string
  default     = "us-east-1"
}

variable "cluster_name" {
  description = "Nom du cluster EKS"
  type        = string
  default     = "eks-shopops"
}

variable "k8s_version" {
  description = "Version Kubernetes EN SUPPORT STANDARD (le sujet impose 1.30, qui n'est plus proposée). Vérifier : aws eks describe-cluster-versions"
  type        = string
  default     = "1.35"
}

variable "node_instance_type" {
  description = "Type d'instance des nœuds EKS"
  type        = string
  default     = "t3.medium"
}

variable "jenkins_instance_type" {
  description = "Type d'instance de Jenkins (t3.small imposé par le sujet ; t3.medium si les builds Maven plantent faute de RAM)"
  type        = string
  default     = "t3.small"
}

variable "key_name" {
  description = "Paire de clés EC2 pour SSH sur Jenkins (le Learner Lab fournit 'vockey')"
  type        = string
  default     = "vockey"
}

variable "admin_cidr" {
  description = "Votre IP publique au format x.x.x.x/32 (accès SSH + interface Jenkins). Obtenir : curl -s https://checkip.amazonaws.com"
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && var.admin_cidr != "0.0.0.0/0"
    error_message = "admin_cidr doit être un CIDR valide et différent de 0.0.0.0/0 (ports restreints exigés)."
  }
}

variable "cpu_alarm_threshold" {
  description = "Seuil (%) de l'alarme CloudWatch sur le CPU des nœuds"
  type        = number
  default     = 75
}
