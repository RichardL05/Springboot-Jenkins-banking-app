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
