output "ec2_public_ip" {
  description = "Public IP address EC2 instance"
  value       = module.ec2.public_ip
}

output "ec2_public_dns" {
  description = "Public DNS EC2 instance"
  value       = module.ec2.public_dns
}

output "ec2_instance_id" {
  description = "ID EC2 instance"
  value       = module.ec2.instance_id
}

output "s3_bucket_name" {
  description = "Nama S3 bucket"
  value       = module.s3.bucket_name
}

output "s3_bucket_arn" {
  description = "ARN S3 bucket"
  value       = module.s3.bucket_arn
}

output "lambda_hello_world_arn" {
  description = "ARN Lambda hello-world"
  value       = module.lambda.hello_world_arn
}

output "lambda_api_handler_url" {
  description = "URL Lambda Function URL untuk api-handler"
  value       = module.lambda.api_handler_url
}

output "app_env_template" {
  description = "Template environment variables untuk aplikasi Node.js"
  value       = <<-EOT
    # Salin nilai ini ke app/.env
    AWS_REGION=${var.aws_region}
    S3_BUCKET_NAME=${module.s3.bucket_name}
    LAMBDA_HELLO_WORLD=${module.lambda.hello_world_function_name}
    LAMBDA_API_HANDLER_URL=${module.lambda.api_handler_url}
    EC2_HOST=${module.ec2.public_ip}
  EOT
  sensitive   = false
}
