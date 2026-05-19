output "hello_world_arn" {
  value = aws_lambda_function.hello_world.arn
}

output "hello_world_function_name" {
  value = aws_lambda_function.hello_world.function_name
}

output "s3_trigger_arn" {
  value = aws_lambda_function.s3_trigger.arn
}

output "api_handler_arn" {
  value = aws_lambda_function.api_handler.arn
}

output "api_handler_url" {
  value = aws_lambda_function_url.api_handler.function_url
}
