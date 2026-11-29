data "aws_vpc" "this" {
  tags = { Name = var.vpc_name }
}

data "aws_subnets" "private" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.this.id]
  }
  filter {
    name   = "tag:Name"
    values = ["*private*"]
  }
}

data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.this.id]
  }
  filter {
    name   = "tag:Name"
    values = ["*public*"]
  }
}

data "aws_security_group" "ci" {
  vpc_id = data.aws_vpc.this.id
  name   = var.ci_security_group_name
}

# Ubuntu Server 24.04 LTS, resolved through Canonical's public SSM parameter (needs ssm:GetParameter on ci-server-role).
# Canonical docs: the volume type in the path is ebs-gp3 for Ubuntu 23.10 and newer.
data "aws_ssm_parameter" "ubuntu_ami" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

locals {
  private_subnets = sort(data.aws_subnets.private.ids)
  public_subnets  = sort(data.aws_subnets.public.ids)
}
