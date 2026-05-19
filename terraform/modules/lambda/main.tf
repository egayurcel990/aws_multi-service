locals {
  lambda_src_path = "${path.module}/../../../lambda"
}

data "aws_caller_identity" "current" {}

# ─────────────────────────────────────────────
# IAM Role untuk Lambda
# ─────────────────────────────────────────────
resource "aws_iam_role" "lambda_role" {
  count = var.existing_role_name == "" ? 1 : 0
  name  = "${var.project_name}-${var.environment}-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_basic" {
  count      = var.existing_role_name == "" ? 1 : 0
  role       = aws_iam_role.lambda_role[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "lambda_s3_policy" {
  count = var.existing_role_name == "" ? 1 : 0
  name  = "${var.project_name}-${var.environment}-lambda-s3-policy"
  role  = aws_iam_role.lambda_role[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "s3:GetObject",
        "s3:PutObject",
        "s3:DeleteObject",
        "s3:ListBucket"
      ]
      Resource = [
        var.s3_bucket_arn,
        "${var.s3_bucket_arn}/*"
      ]
    }]
  })
}

locals {
  lambda_role_arn = var.existing_role_name != "" ? "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.existing_role_name}" : aws_iam_role.lambda_role[0].arn
}

# ─────────────────────────────────────────────
# Package Lambda Functions
# ─────────────────────────────────────────────
data "archive_file" "hello_world" {
  type        = "zip"
  source_dir  = "${local.lambda_src_path}/hello-world"
  output_path = "${path.module}/zips/hello-world.zip"
}

data "archive_file" "s3_trigger" {
  type        = "zip"
  source_dir  = "${local.lambda_src_path}/s3-trigger"
  output_path = "${path.module}/zips/s3-trigger.zip"
}

data "archive_file" "api_handler" {
  type        = "zip"
  source_dir  = "${local.lambda_src_path}/api-handler"
  output_path = "${path.module}/zips/api-handler.zip"
}

# ─────────────────────────────────────────────
# Lambda: hello-world
# ─────────────────────────────────────────────
resource "aws_lambda_function" "hello_world" {
  function_name    = "${var.project_name}-${var.environment}-hello-world"
  filename         = data.archive_file.hello_world.output_path
  source_code_hash = data.archive_file.hello_world.output_base64sha256
  role             = local.lambda_role_arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.12"
  timeout          = 10

  environment {
    variables = {
      ENV          = var.environment
      PROJECT_NAME = var.project_name
    }
  }
}

# ─────────────────────────────────────────────
# Lambda: s3-trigger
# ─────────────────────────────────────────────
resource "aws_lambda_function" "s3_trigger" {
  function_name    = "${var.project_name}-${var.environment}-s3-trigger"
  filename         = data.archive_file.s3_trigger.output_path
  source_code_hash = data.archive_file.s3_trigger.output_base64sha256
  role             = local.lambda_role_arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.12"
  timeout          = 30

  environment {
    variables = {
      S3_BUCKET = var.s3_bucket_name
      ENV       = var.environment
    }
  }
}

# Izinkan S3 memanggil Lambda
resource "aws_lambda_permission" "s3_invoke" {
  statement_id  = "AllowS3Invoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.s3_trigger.function_name
  principal     = "s3.amazonaws.com"
  source_arn    = var.s3_bucket_arn
}

# S3 event notification ke Lambda
resource "aws_s3_bucket_notification" "upload_trigger" {
  bucket = var.s3_bucket_name

  lambda_function {
    lambda_function_arn = aws_lambda_function.s3_trigger.arn
    events              = ["s3:ObjectCreated:*"]
    filter_prefix       = "uploads/"
  }

  depends_on = [aws_lambda_permission.s3_invoke]
}

# ─────────────────────────────────────────────
# Lambda: api-handler (dengan Function URL)
# ─────────────────────────────────────────────
resource "aws_lambda_function" "api_handler" {
  function_name    = "${var.project_name}-${var.environment}-api-handler"
  filename         = data.archive_file.api_handler.output_path
  source_code_hash = data.archive_file.api_handler.output_base64sha256
  role             = local.lambda_role_arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.12"
  timeout          = 30

  environment {
    variables = {
      S3_BUCKET = var.s3_bucket_name
      ENV       = var.environment
    }
  }
}

# Lambda Function URL (tanpa API Gateway, lebih simple untuk belajar)
resource "aws_lambda_function_url" "api_handler" {
  function_name      = aws_lambda_function.api_handler.function_name
  authorization_type = "NONE" # Ganti ke "AWS_IAM" di production

  cors {
    allow_credentials = false
    allow_origins     = ["*"]
    allow_methods     = ["GET", "POST", "DELETE"]
    allow_headers     = ["content-type"]
    max_age           = 86400
  }
}
