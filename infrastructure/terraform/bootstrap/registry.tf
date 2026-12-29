# Images stay here when the dev environment is deleted, so that a new session starts quickly.
resource "aws_ecr_repository" "api" {
  name                 = "cloudops-hub-api"
  image_tag_mutability = "IMMUTABLE" # a tag always means the same image
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "api" {
  repository = aws_ecr_repository.api.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the newest 5 images, because storage is billed"
      selection    = { tagStatus = "any", countType = "imageCountMoreThan", countNumber = 5 }
      action       = { type = "expire" }
    }]
  })
}
