# Services managés : DynamoDB (panier + incidents) et S3 (rapports d'incident)

data "aws_caller_identity" "me" {}

# Table du panier. Le microservice cart interroge un index secondaire global
# sur "customerId" : sans lui, l'application échoue. (Le squelette du sujet l'oublie.)
resource "aws_dynamodb_table" "carts" {
  name         = "shopops-carts"
  billing_mode = "PAY_PER_REQUEST" # On-Demand : on ne paie qu'à la requête
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  attribute {
    name = "customerId"
    type = "S"
  }

  global_secondary_index {
    name            = "idx_global_customerId"
    hash_key        = "customerId"
    projection_type = "ALL"
  }
}

resource "aws_dynamodb_table" "incidents" {
  name         = "shopops-incidents"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }
}

resource "aws_s3_bucket" "reports" {
  bucket        = "shopops-reports-${data.aws_caller_identity.me.account_id}"
  force_destroy = true # vidé automatiquement au terraform destroy
}

resource "aws_s3_bucket_public_access_block" "reports" {
  bucket                  = aws_s3_bucket.reports.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
