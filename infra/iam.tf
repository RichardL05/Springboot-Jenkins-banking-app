# Role that the three Kubernetes nodes (EC2 instances) run as.
# The EC2 service assumes it, so no access keys are stored on the nodes.
resource "aws_iam_role" "node" {
  name = "${var.name_prefix}-k8s-node-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "node_ecr_read" {
  role       = aws_iam_role.node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

resource "aws_iam_role_policy_attachment" "node_ssm" {
  role       = aws_iam_role.node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# EC2 attaches a role to an instance through an instance profile.
resource "aws_iam_instance_profile" "node" {
  name = "${var.name_prefix}-k8s-node-profile"
  role = aws_iam_role.node.name
}
