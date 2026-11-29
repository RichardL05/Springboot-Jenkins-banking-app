# Create this S3 bucket by hand first (versioning ON). The bucket name must be globally unique.
# If you pick a different name, change it here and nowhere else.
bucket       = "richard-banking-demo-tfstate-aps1"
key          = "banking-demo/terraform.tfstate"
region       = "ap-south-1"
encrypt      = true
use_lockfile = true # S3 native locking, no DynamoDB table needed (Terraform 1.10+)
