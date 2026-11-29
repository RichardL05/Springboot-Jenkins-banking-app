# main.tf: all the resources, in the order they are built.
# Provider versions are in versions.tf, inputs in variables.tf, results in outputs.tf.

# ============================================================
# 1. Look up what already exists (VPC, subnets, sg-ci, Ubuntu image)
# ============================================================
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

# ============================================================
# 2. IAM role for the three Kubernetes nodes
# ============================================================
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

# ============================================================
# 3. Security groups (firewalls) for the ALB and the nodes
# ============================================================
resource "aws_security_group" "alb" {
  name        = "${var.name_prefix}-alb-sg"
  description = "Public load balancer for the banking app and Grafana"
  vpc_id      = data.aws_vpc.this.id
}

resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  for_each          = toset(var.allowed_cidr_blocks)
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_ingress_rule" "alb_grafana" {
  for_each          = toset(var.allowed_cidr_blocks)
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 3000
  to_port           = 3000
}

resource "aws_vpc_security_group_egress_rule" "alb_all" {
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_security_group" "nodes" {
  name        = "${var.name_prefix}-k8s-nodes-sg"
  description = "Kubernetes nodes in the private subnets"
  vpc_id      = data.aws_vpc.this.id
}

# Nodes talk to each other freely (API server, kubelet, pod network)
resource "aws_vpc_security_group_ingress_rule" "nodes_self" {
  security_group_id            = aws_security_group.nodes.id
  referenced_security_group_id = aws_security_group.nodes.id
  ip_protocol                  = "-1"
}

# Ansible (SSH) and Jenkins/kubectl/helm (API server) come from the build server
resource "aws_vpc_security_group_ingress_rule" "nodes_ssh_from_ci" {
  security_group_id            = aws_security_group.nodes.id
  referenced_security_group_id = data.aws_security_group.ci.id
  ip_protocol                  = "tcp"
  from_port                    = 22
  to_port                      = 22
}

resource "aws_vpc_security_group_ingress_rule" "nodes_api_from_ci" {
  security_group_id            = aws_security_group.nodes.id
  referenced_security_group_id = data.aws_security_group.ci.id
  ip_protocol                  = "tcp"
  from_port                    = 6443
  to_port                      = 6443
}

# The ALB reaches the app and Grafana through NodePorts
resource "aws_vpc_security_group_ingress_rule" "nodes_app_from_alb" {
  security_group_id            = aws_security_group.nodes.id
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = 30080
  to_port                      = 30080
}

resource "aws_vpc_security_group_ingress_rule" "nodes_grafana_from_alb" {
  security_group_id            = aws_security_group.nodes.id
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = 30030
  to_port                      = 30030
}

# Outbound goes through the NAT Gateway (image pulls, apt, GitHub)
resource "aws_vpc_security_group_egress_rule" "nodes_all" {
  security_group_id = aws_security_group.nodes.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# ============================================================
# 4. SSH key pair
# ============================================================
# SSH key pair for Ansible. Terraform creates it; the private key lands on the build server.
# The key is also stored in the Terraform state, so keep the state bucket private (it is).
resource "tls_private_key" "k8s" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "k8s" {
  key_name   = "${var.name_prefix}-k8s"
  public_key = tls_private_key.k8s.public_key_openssh
}

resource "local_sensitive_file" "k8s_pem" {
  content         = tls_private_key.k8s.private_key_pem
  filename        = "${path.module}/../ansible/banking-k8s.pem"
  file_permission = "0600"
}

# ============================================================
# 5. The three servers
# ============================================================
resource "aws_instance" "control_plane" {
  ami                    = data.aws_ssm_parameter.ubuntu_ami.value
  instance_type          = var.control_plane_instance_type
  subnet_id              = local.private_subnets[0]
  vpc_security_group_ids = [aws_security_group.nodes.id]
  iam_instance_profile   = aws_iam_instance_profile.node.name
  key_name               = aws_key_pair.k8s.key_name

  root_block_device {
    volume_size = var.root_volume_gb
    volume_type = "gp3"
    encrypted   = true
  }

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  tags = { Name = "${var.name_prefix}-control-plane" }

  lifecycle {
    # A newer Ubuntu image must never replace a running node
    ignore_changes = [ami]
  }
}

resource "aws_instance" "worker" {
  count                  = var.worker_count
  ami                    = data.aws_ssm_parameter.ubuntu_ami.value
  instance_type          = var.worker_instance_type
  subnet_id              = local.private_subnets[(count.index + 1) % length(local.private_subnets)]
  vpc_security_group_ids = [aws_security_group.nodes.id]
  iam_instance_profile   = aws_iam_instance_profile.node.name
  key_name               = aws_key_pair.k8s.key_name

  root_block_device {
    volume_size = var.root_volume_gb
    volume_type = "gp3"
    encrypted   = true
  }

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  tags = { Name = "${var.name_prefix}-worker-${count.index + 1}" }

  lifecycle {
    ignore_changes = [ami]
  }
}

# ============================================================
# 6. Load balancer
# ============================================================
resource "aws_lb" "app" {
  name               = "${var.name_prefix}-alb"
  load_balancer_type = "application"
  internal           = false
  subnets            = local.public_subnets
  security_groups    = [aws_security_group.alb.id]
}

# Banking app: ALB :80 -> NodePort 30080 on the workers
resource "aws_lb_target_group" "app" {
  name        = "${var.name_prefix}-app-tg"
  port        = 30080
  protocol    = "HTTP"
  vpc_id      = data.aws_vpc.this.id
  target_type = "instance"

  health_check {
    path                = "/actuator/health"
    matcher             = "200"
    interval            = 15
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}

# Grafana: ALB :3000 -> NodePort 30030 on the workers
resource "aws_lb_target_group" "grafana" {
  name        = "${var.name_prefix}-grafana-tg"
  port        = 30030
  protocol    = "HTTP"
  vpc_id      = data.aws_vpc.this.id
  target_type = "instance"

  health_check {
    path                = "/api/health"
    matcher             = "200"
    interval            = 15
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}

resource "aws_lb_target_group_attachment" "app" {
  count            = var.worker_count
  target_group_arn = aws_lb_target_group.app.arn
  target_id        = aws_instance.worker[count.index].id
}

resource "aws_lb_target_group_attachment" "grafana" {
  count            = var.worker_count
  target_group_arn = aws_lb_target_group.grafana.arn
  target_id        = aws_instance.worker[count.index].id
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

resource "aws_lb_listener" "grafana" {
  load_balancer_arn = aws_lb.app.arn
  port              = 3000
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.grafana.arn
  }
}

# ============================================================
# 7. Image repository
# ============================================================
resource "aws_ecr_repository" "banking" {
  name                 = "banking-demo"
  image_tag_mutability = "MUTABLE"
  force_delete         = true # lets "terraform destroy" remove the repo even with images in it

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "banking" {
  repository = aws_ecr_repository.banking.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the last 10 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 10
      }
      action = { type = "expire" }
    }]
  })
}

# ============================================================
# 8. Ansible inventory file
# ============================================================
# Ansible inventory written by Terraform, so Ansible always sees the real node IPs.
resource "local_file" "ansible_inventory" {
  filename = "${path.module}/../ansible/inventory.ini"
  content  = <<-EOT
    [control_plane]
    cp ansible_host=${aws_instance.control_plane.private_ip}

    [workers]
    %{for i, w in aws_instance.worker~}
    worker${i + 1} ansible_host=${w.private_ip}
    %{endfor~}

    [all:vars]
    ansible_user=ubuntu
    ansible_ssh_private_key_file=${abspath(local_sensitive_file.k8s_pem.filename)}
    ansible_ssh_common_args='-o StrictHostKeyChecking=no'
  EOT
}
