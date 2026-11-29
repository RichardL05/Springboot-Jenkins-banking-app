# docs/

- `REPO-GUIDE.md`: the main setup guide. It covers the placeholders to edit, the tools to install on the build server, the Jenkins settings, the pre-flight checks and teardown. **Start here.**

Each folder also has its own README that explains what is inside and how to run it by hand:

| Folder | Explains |
|---|---|
| `infra/` | Terraform: servers, firewalls, load balancer, ECR |
| `ansible/` | Building the Kubernetes cluster with kubeadm |
| `chart/` | Helm chart for the banking app |
| `monitoring/` | Prometheus and Grafana settings |
