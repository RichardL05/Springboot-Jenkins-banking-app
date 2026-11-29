# docs/

## The big picture: what runs, in what order

```
infra/      Terraform creates 3 servers, firewalls, load balancer, ECR
   |
ansible/    Ansible turns the 3 servers into a Kubernetes cluster
   |
chart/      Helm puts the banking app on the cluster
   |
monitoring/ Helm adds Prometheus and Grafana
```

Jenkins runs all of this for you from the `Jenkinsfile`. The first run does every step. Later runs skip `infra/` and `ansible/` when nothing changed there.


- `REPO-GUIDE.md`: the main setup guide. It covers the placeholders to edit, the tools to install on the build server, the Jenkins settings, the pre-flight checks and teardown. **Start here.**

Each folder also has its own README that explains what is inside and how to run it by hand:

| Folder | Explains |
|---|---|
| `infra/` | Terraform: servers, firewalls, load balancer, ECR |
| `ansible/` | Building the Kubernetes cluster with kubeadm |
| `chart/` | Helm chart for the banking app |
| `monitoring/` | Prometheus and Grafana settings |
