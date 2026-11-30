# Edit before the first pipeline run.
vpc_name = "Springboot_Banking_app_VPC-vpc"

# Name of the build server security group created by hand
ci_security_group_name = "ec2-sg-ci"

# Tighten this to your own IP, for example ["203.0.113.10/32", "<build-server-public-ip>/32"]
allowed_cidr_blocks = ["0.0.0.0/0"]

# One worker keeps the account inside its 8 vCPU limit for T-family instances
# (build server 4 + control plane 2 + 1 worker 2). Raise to 2 after a quota increase.
worker_count = 1
