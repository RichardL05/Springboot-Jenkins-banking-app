output "alb_dns_name" {
  description = "Open http://<this> for the banking app and http://<this>:3000 for Grafana"
  value       = aws_lb.app.dns_name
}

output "ecr_repository_url" {
  value = aws_ecr_repository.banking.repository_url
}

output "control_plane_private_ip" {
  value = aws_instance.control_plane.private_ip
}

output "worker_private_ips" {
  value = aws_instance.worker[*].private_ip
}
