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
