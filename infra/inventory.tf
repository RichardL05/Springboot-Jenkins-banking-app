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
