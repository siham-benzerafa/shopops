# Un dépôt ECR par microservice (retail-ui, retail-catalog, retail-carts, retail-orders, retail-checkout)

locals {
  services = ["ui", "catalog", "carts", "orders", "checkout"]
}

resource "aws_ecr_repository" "svc" {
  for_each = toset(local.services)

  name         = "retail-${each.key}"
  force_delete = true # permet le terraform destroy même si des images sont présentes

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "keep_last" {
  for_each   = aws_ecr_repository.svc
  repository = each.value.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Garder seulement les 10 dernières images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 10
      }
      action = { type = "expire" }
    }]
  })
}
