variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "vpc_name" {
  description = "Value of the Name tag on the VPC you created by hand (VPC console > Your VPCs > Name column)."
  type        = string

  validation {
    condition     = !startswith(var.vpc_name, "CHANGE-ME")
    error_message = "Set vpc_name in infra/terraform.tfvars to the Name of your VPC."
  }
}

variable "ci_security_group_name" {
  description = "Group name of the build server security group created by hand."
  type        = string
  default     = "ec2-sg-ci"
}

variable "name_prefix" {
  type    = string
  default = "banking"
}

variable "control_plane_instance_type" {
  type    = string
  default = "t3.medium"
}

variable "worker_instance_type" {
  type    = string
  default = "t3.large"
}

variable "worker_count" {
  type    = number
  default = 2
}

variable "root_volume_gb" {
  type    = number
  default = 30
}

variable "allowed_cidr_blocks" {
  description = "Who may open the app (port 80) and Grafana (port 3000) on the load balancer. Use your own IP/32 where you can. The build server public IP must be included for the smoke test."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}
