# infra/ — Terraform

**In one sentence:** Terraform creates the servers, firewalls, load balancer and image repository in AWS.

**Runs first:** nothing else can start until these exist.

## What is this folder?

Terraform is a tool where you describe AWS resources in text files, and it creates them for you. This folder describes everything the Kubernetes cluster needs **inside the VPC you built by hand**: three servers, firewalls, a load balancer and an image repository.

You do not have to run it yourself. Jenkins runs it in three stages: "Terraform plan", "Manual approval" and "Terraform apply". You can also run it by hand from the build server (see below).

## What gets created

| Resource | Details |
|---|---|
| EC2 servers (Ubuntu 26.04) | 1 control plane (`t3.medium`) and 1 worker by default (`t3.large`, set by `worker_count` in `terraform.tfvars`), in the private subnets |
| IAM role + instance profile | Lets the servers pull images from ECR |
| 2 security groups (firewalls) | One for the load balancer, one for the three servers |
| SSH key pair | Terraform creates it. The private key is saved to `ansible/banking-k8s.pem` |
| Application Load Balancer | Port 80 goes to the banking app, port 3000 goes to Grafana |
| ECR repository `banking-demo` | Where Jenkins pushes the Docker image |
| `ansible/inventory.ini` | A file listing the server IPs, so Ansible knows where to connect |

## The files, one by one

Each file has one job. Terraform reads all the `.tf` files in this folder together, so the order does not matter, but this is the order the resources depend on each other.

| Order | File | What it does | Do you edit it? |
|---|---|---|---|
| 1 | `versions.tf` | Sets the minimum Terraform (1.10) and provider versions, and says "keep state in S3" | No |
| 2 | `backend.hcl` | Gives the S3 bucket name, path and region for the state file | Only if you change the bucket name |
| 3 | `variables.tf` | Lists the settings that can change: instance types, worker count, allowed IP ranges | Rarely |
| 4 | `terraform.tfvars` | **Your values.** Holds `vpc_name` and `ci_security_group_name` | **Yes, before the first run** |
| 5 | `data.tf` | Looks up what already exists: your VPC, subnets, the `ec2-sg-ci` security group, the Ubuntu 26.04 image | No |
| 6 | `iam.tf` | Creates the IAM role and instance profile for the three servers (pull from ECR, SSM) | No |
| 7 | `security.tf` | Creates two security groups (firewalls): one for the load balancer, one for the servers | No |
| 8 | `keys.tf` | Creates the SSH key pair and saves the private key to `ansible/banking-k8s.pem` | No |
| 9 | `ec2.tf` | Creates the servers: 1 control plane (`t3.medium`) and `worker_count` workers (`t3.large`, default 1 in `terraform.tfvars`) in the private subnets | No |
| 10 | `alb.tf` | Creates the public load balancer: port 80 goes to the app, port 3000 goes to Grafana | No |
| 11 | `ecr.tf` | Creates the ECR repository `banking-demo` | No |
| 12 | `inventory.tf` | Writes `ansible/inventory.ini` with the server IPs for Ansible | No |
| 13 | `outputs.tf` | Prints the load balancer address, ECR URL and server IPs at the end | No |

`backend.hcl` and `terraform.tfvars` are not `.tf` files. `terraform.tfvars` is picked up automatically. `backend.hcl` is passed with `-backend-config=backend.hcl` on `terraform init`.

## Key ideas in plain words

- **State**: Terraform's notebook of what it has created. Without it, Terraform would not know what already exists. We keep it in S3 so it survives if the build server is lost.
- **Lock file** (`use_lockfile = true`): a small file in the bucket that stops two runs from changing the same infrastructure at once.
- **Plan vs apply**: `plan` only shows what would change. `apply` makes the change. Jenkins always plans, and only applies after you click Proceed.

## Before the first run

1. Create the S3 bucket for the state, with **versioning on**. The name must match `bucket` in `backend.hcl` (default `richard-banking-demo-tfstate-aps1`).
2. In `terraform.tfvars`, set `vpc_name` to the **Name tag** of your VPC.
3. Make sure the build server's security group is named `ec2-sg-ci` (the value of `ci_security_group_name`).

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
