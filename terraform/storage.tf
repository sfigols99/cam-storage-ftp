resource "aws_s3_bucket" "recordings" {
  count         = var.enable_object_storage ? 1 : 0
  bucket_prefix = "${var.name}-"
  force_destroy = false
}

resource "aws_s3_bucket_public_access_block" "recordings" {
  count  = var.enable_object_storage ? 1 : 0
  bucket = aws_s3_bucket.recordings[0].id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "require_tls" {
  count  = var.enable_object_storage ? 1 : 0
  bucket = aws_s3_bucket.recordings[0].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource  = [aws_s3_bucket.recordings[0].arn, "${aws_s3_bucket.recordings[0].arn}/*"]
      Condition = { Bool = { "aws:SecureTransport" = "false" } }
    }]
  })
}
