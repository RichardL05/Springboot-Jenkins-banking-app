# infra/ — Terraform

## What is this folder?

Terraform is a tool where you describe AWS resources in text files, and it creates them for you. This folder describes everything the Kubernetes cluster needs **inside the VPC you built by hand**: three servers, firewalls, a load balancer and an image repository.

You do not have to run it yourself. Jenkins runs it in three stages: "Terraform plan", "Manual approval" and "Terraform apply". You can also run it by hand from the build server (see below).

## What gets created

| Resource | Details |
|---|---|
| 3 EC2 servers (Ubuntu 24.04) | 1 control plane (`t3.medium`) and 2 workers (`t3.large`), in the private subnets |
| IAM role + instance profile | Lets the servers pull images from ECR |
| 2 security groups (firewalls) | One for the load balancer, one for the three servers |
| SSH key pair | Terraform creates it. The private key is saved to `ansible/banking-k8s.pem` |
| Application Load Balancer | Port 80 goes to the banking app, port 3000 goes to Grafana |
| ECR repository `banking-demo` | Where Jenkins pushes the Docker image |
| `ansible/inventory.ini` | A file listing the server IPs, so Ansible knows where to connect |

## The files, and what to read first

| File | What it does |
|---|---|
| `versions.tf` | Minimum Terraform (1.10) and provider versions, and says "store state in S3" |
| `backend.hcl` | The S3 bucket name, path and region for the state file |
| `variables.tf` | The settings you can change (instance types, worker count, allowed IP ranges) |
| `terraform.tfvars` | **Your values.** You must edit `vpc_name` here |
| `main.tf` | All the resources, in build order: look-ups, IAM, security groups, key pair, servers, load balancer, ECR, inventory |
| `outputs.tf` | What Terraform prints at the end: load balancer address, ECR URL, server IPs |

Terraform reads every `.tf` file in the folder as one configuration. `backend.hcl` and `terraform.tfvars` are not `.tf` files, so they are passed in separately (`-backend-config=backend.hcl` is added by hand or by Jenkins; `terraform.tfvars` is picked up automatically).

## Key ideas in plain words

- **State**: Terraform's notebook of what it has created. Without it, Terraform would not know what already exists. We keep it in S3 so it survives if the build server is lost.
- **Lock file** (`use_lockfile = true`): a small file in the bucket that stops two runs from changing the same infrastructure at once.
- **Plan vs apply**: `plan` only shows what would change. `apply` makes the change. Jenkins always plans, and only applies after you click Proceed.

## Before the first run

1. Create the S3 bucket for the state, with **versioning on**. The name must match `bucket` in `backend.hcl` (default `richard-banking-demo-tfstate-aps1`).
2. In `terraform.tfvars`, set `vpc_name` to the **Name tag** of your VPC.
3. Make sure the build server's security group is named `sg-ci`.

## Run by hand (from the build server)

```
cd infra
terraform init -backend-config=backend.hcl   # connect to S3 and download providers
terraform validate                           # check the code for mistakes
terraform plan                               # show what would be created
terraform apply                              # create it (type yes)
terraform output                             # show the load balancer address, IPs
```

## Common errors

| Message | Meaning and fix |
|---|---|
| `NoSuchBucket` on `init` | The state bucket does not exist yet, or the name in `backend.hcl` is wrong |
| `no matching EC2 VPC found` | `vpc_name` does not match the VPC's Name tag |
| `Error acquiring the state lock` | Another run is in progress, or a killed run left the lock behind. Use `terraform force-unlock <ID>` only if no run is active |
| `AccessDenied` | `ci-server-role` is missing a permission (EC2, ELB, ECR, IAM, S3 or `ssm:GetParameter`) |

## Delete everything this folder created

```
terraform destroy
```

This removes the servers, load balancer, security groups, key pair and ECR repository. It does not remove the VPC, NAT Gateway, build server or the state bucket, because you created those by hand.
