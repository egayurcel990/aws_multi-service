resource "random_id" "bucket_suffix" {
  byte_length = 4
}

# ─────────────────────────────────────────────
# S3 Bucket
# ─────────────────────────────────────────────
resource "aws_s3_bucket" "main" {
  bucket        = "${var.project_name}-${var.environment}-${random_id.bucket_suffix.hex}"
  force_destroy = true # Memudahkan cleanup saat belajar

  tags = {
    Name = "${var.project_name}-${var.environment}-bucket"
  }
}

# Block semua public access (best practice)
resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Aktifkan versioning
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enkripsi default (AES-256)
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# CORS — supaya bisa diakses dari browser
resource "aws_s3_bucket_cors_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  cors_rule {
    allowed_headers = ["*"]
    allowed_methods = ["GET", "PUT", "POST", "DELETE"]
    allowed_origins = ["*"] # Ganti dengan domain Anda di production
    expose_headers  = ["ETag"]
    max_age_seconds = 3000
  }
}

# Folder struktur (objects kosong sebagai marker)
resource "aws_s3_object" "uploads_folder" {
  bucket  = aws_s3_bucket.main.id
  key     = "uploads/"
  content = ""
}

resource "aws_s3_object" "processed_folder" {
  bucket  = aws_s3_bucket.main.id
  key     = "processed/"
  content = ""
}
