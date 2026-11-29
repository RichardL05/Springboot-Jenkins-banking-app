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
