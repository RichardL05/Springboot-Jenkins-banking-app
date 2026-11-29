# infra/ (Terraform)

Creates the AWS resources for the Kubernetes cluster inside the VPC you built by hand.
Jenkins runs it for you (stages "Terraform plan", "Manual approval", "Terraform apply"). You can also run it by hand from the build server.

## What it creates

| File | Creates |
|---|---|
| `versions.tf` | Provider versions and the S3 state backend (settings come from `backend.hcl`) |
| `backend.hcl` | State bucket name, key and region |
| `variables.tf` | Settings you can change (instance types, worker count, allowed CIDRs) |
| `terraform.tfvars` | Your values. **Edit `vpc_name` before the first run.** |
| `data.tf` | Looks up your VPC, subnets, the `sg-ci` security group and the Ubuntu 24.04 image |
| `iam.tf` | IAM role and instance profile for the three nodes (ECR read, SSM) |
| `security.tf` | Security groups for the ALB and the nodes |
| `keys.tf` | SSH key pair. The private key is saved to `ansible/banking-k8s.pem` |
| `ec2.tf` | 1 control plane (`t3.medium`) and 2 workers (`t3.large`) in the private subnets |
| `alb.tf` | Public load balancer: port 80 to the app, port 3000 to Grafana |
| `ecr.tf` | ECR repository `banking-demo` |
| `inventory.tf` | Writes `ansible/inventory.ini` with the node IPs |
| `outputs.tf` | ALB address, ECR URL, node IPs |

## Before the first run

1. Create the state bucket in S3 (versioning on). The name must match `backend.hcl`.
2. Set `vpc_name` in `terraform.tfvars` to the Name tag of your VPC.
3. The build server security group must be named `sg-ci`.

## Run by hand

```
cd infra
terraform init -backend-config=backend.hcl
terraform validate
terraform plan
terraform apply
terraform output
```

## Delete everything this folder created

```
terraform destroy
```
