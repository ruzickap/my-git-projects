# Guards in main.tf: the container-image-scans DynamoDB table must stay in the AWS Always Free tier.
# The providers are mocked: no AWS access.
mock_provider "aws" {
  # The alarm and the e-mail subscription validate the ARN
  mock_resource "aws_sns_topic" {
    defaults = {
      arn = "arn:aws:sns:eu-central-1:123456789012:cloudwatch-alarms"
    }
  }
}

run "dynamodb_stays_in_free_tier" {
  command = plan

  assert {
    condition     = aws_dynamodb_table.container_image_scans.billing_mode == "PROVISIONED" && aws_dynamodb_table.container_image_scans.table_class == "STANDARD"
    error_message = "The free tier covers only PROVISIONED capacity of the STANDARD table class"
  }

  assert {
    condition     = aws_dynamodb_table.container_image_scans.read_capacity <= 2
    error_message = "Max. 2 RCU - the public reads must stay below the 100 GB/month free data transfer out (2 RCU x 8 KB/s = ~42 GB/month)"
  }

  assert {
    condition     = aws_dynamodb_table.container_image_scans.write_capacity <= 25
    error_message = "The free tier covers max. 25 WCU (for all tables in the region together)"
  }

  assert {
    condition     = !aws_dynamodb_table.container_image_scans.point_in_time_recovery[0].enabled && length(aws_dynamodb_table.container_image_scans.global_secondary_index) == 0
    error_message = "Point-in-time recovery is paid and global secondary indexes use the shared free capacity"
  }
}
