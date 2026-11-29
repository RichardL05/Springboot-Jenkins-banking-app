resource "aws_ecr_repository" "banking" {
  name                 = "banking-demo"
  image_tag_mutability = "MUTABLE"
  force_delete         = true # lets "terraform destroy" remove the repo even with images in it

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "banking" {
  repository = aws_ecr_repository.banking.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the last 10 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 10
      }
      action = { type = "expire" }
    }]
  })
}
