# Repository guide

## What is in this repo

| Path | Purpose |
|---|---|
| `src/`, `pom.xml` | Spring Boot banking app (Java 21). `src/test` has 8 unit tests. |
| `Dockerfile` | Multi-stage image. The container listens on 8080. |
| `Jenkinsfile` | The whole pipeline (12 stages plus success/failure email). |
| `infra/` | Terraform: nodes, node IAM role, security groups, ECR, ALB, SSH key pair. |
| `ansible/` | Builds the kubeadm Kubernetes cluster on the three nodes and installs Calico as the pod network. |
| `chart/` | Helm chart for the banking app. |
| `monitoring/values.yaml` | Values for the Prometheus + Grafana Helm chart. |

## Things you must edit before the first run

0. Check `pod_cidr` in `ansible/group_vars/all.yml` (default `192.168.0.0/16`, used by Calico). It must not overlap your VPC CIDR. Look at the VPC CIDR in the console; the wizard default `10.0.0.0/16` is fine.

1. `infra/terraform.tfvars`: `vpc_name` is the Name tag of your VPC (`Springboot_Banking_app_VPC-vpc`) and `ci_security_group_name` is the build server security group (`ec2-sg-ci`). Change them if yours differ.
2. `infra/backend.hcl`: the S3 bucket name. Default is `richard-banking-demo-tfstate-aps1`. Create the bucket by hand with versioning on, or change the name.
3. `Jenkinsfile`: set `NOTIFY_EMAIL`.
4. The build server security group is `ec2-sg-ci`. If you rename it, change `ci_security_group_name` in `infra/terraform.tfvars`.
5. Optional: put your own IP in `allowed_cidr_blocks`. The build server public IP must be allowed too, because the smoke test calls the ALB.

## One-time setup on the build server

Build server: `ec2-build-server`, Ubuntu Server 26.04 LTS (x86), `t3.xlarge`, 40 GB gp3, in the public subnet, with the `ci-server-role` IAM role. The Kubernetes nodes created by Terraform also use Ubuntu Server 26.04 LTS.

Tools (as the `jenkins` user can run them): Java 21 (install `openjdk-21-jdk-headless` explicitly, because 26.04 defaults to a newer Java; the JDK is needed to compile), Maven, Git, Docker (jenkins in the `docker` group), Jenkins, SonarQube, Terraform 1.10 or newer, Ansible, AWS CLI v2, kubectl, **Helm**, Trivy.

Jenkins:
- Plugins: Pipeline, Git, GitHub, SonarQube Scanner, Email Extension, Credentials Binding, JUnit.
- SonarQube runs as a Docker container on the build server, published on port **8082** (`-p 8082:9000`). Some networks block port 9000. In Jenkins use the server URL `http://localhost:8082`.
- SonarQube server named `sonarqube` (Manage Jenkins > System) and a token credential for it.
- Credentials (Secret text): `banking-demo-password` (the app demo password) and `grafana-admin-password`.
- Email Extension SMTP settings: Amazon SES SMTP endpoint `email-smtp.ap-south-1.amazonaws.com`, port 465 with SSL, the SMTP credentials stored as a Jenkins credential `ses-smtp`. The sender (System Admin e-mail address) must be a verified SES identity.
- Webhook from GitHub to `http://<build-server>:8080/github-webhook/`.
- **SonarQube webhook (mandatory for the quality gate):** in SonarQube go to Administration > Configuration > Webhooks and add `http://<build-server-private-ip>:8080/sonarqube-webhook/` (use the server's private IP, not `localhost`, because SonarQube runs inside a container). SonarQube blocks private addresses by default: in this version, turn off **Administration > Configuration > General settings > Security > Enable local webhooks validation** first, otherwise the webhook is rejected. Safe for a lab, not for production. Without it the `waitForQualityGate` step waits until its 10 minute timeout.

`ci-server-role` needs permission for EC2, ELB, ECR, IAM (create the node role and profile), the state bucket, and `ssm:GetParameter`.

## Pre-flight checks (run these on the build server before the first pipeline run)

```
cd infra && terraform init -backend-config=backend.hcl && terraform validate && cd ..
ansible-playbook --syntax-check -i localhost, ansible/k8s-cluster.yml
helm lint chart --set image.repository=x --set-string demoPassword=x
helm template banking-demo chart --set image.repository=x --set-string demoPassword=x > /dev/null
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts && helm repo update
helm show values prometheus-community/kube-prometheus-stack > /tmp/kps-values.yaml
grep -nE "^(alertmanager|kubeControllerManager|kubeScheduler|kubeEtcd|kubeProxy):" /tmp/kps-values.yaml
grep -nE "^grafana:|adminPassword|nodePort" /tmp/kps-values.yaml | head
```

The last three lines confirm that every key used in `monitoring/values.yaml` still exists in the chart version you install. Helm ignores unknown keys silently, so a renamed key would not raise an error.

## Run the app locally on the build server (Jenkins already uses 8080)

```
mvn -B clean package
PORT=8081 BIND_ADDRESS=0.0.0.0 java -jar target/banking-demo-0.1.0.jar
```

## Teardown

```
cd infra
terraform init -backend-config=backend.hcl
terraform destroy
```

Then delete by hand what Terraform did not create: the NAT Gateway, VPC, build server, Elastic IPs and the state bucket.

## Known limits

- Prometheus data lives on the pod's temporary disk. It is lost when the pod restarts.
- The ECR pull secret is refreshed on every pipeline run. If a node is replaced more than 12 hours after the last run, the pull can fail until the next run.
- The app exposes only `/actuator/health`. Prometheus shows cluster and node metrics, not JVM metrics from the app.
