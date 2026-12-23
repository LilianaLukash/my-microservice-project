output "bucket_url" {
  description = "HTTPS URL of the Terraform state S3 bucket"
  value       = "https://${aws_s3_bucket.terraform_state.bucket_regional_domain_name}"
}

output "bucket_name" {
  description = "Name of the Terraform state S3 bucket"
  value       = aws_s3_bucket.terraform_state.bucket
}

output "bucket_arn" {
  description = "ARN of the Terraform state S3 bucket"
  value       = aws_s3_bucket.terraform_state.arn
}

output "dynamodb_table_name" {
  description = "Name of the DynamoDB table used for state locking"
  value       = aws_dynamodb_table.terraform_locks.name
}
