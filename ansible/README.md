# ansible/ — builds the Kubernetes cluster

**In one sentence:** Ansible connects to the 3 servers Terraform made and installs Kubernetes on them.

**Runs after:** `infra/` (Terraform). **Runs before:** `chart/` (the app needs a cluster to run on).

## What is this folder?

Terraform gives us three empty Ubuntu servers. Ansible logs in to them over SSH and turns them into a Kubernetes cluster, using a tool called **kubeadm**. Jenkins runs it in the "Ansible kubeadm" stage.

Running it again is safe: every step first checks whether it is already done, so it skips work that exists.

## Files

| File | Purpose |
|---|---|
| `k8s-cluster.yml` | The playbook: the list of steps Ansible performs |
| `group_vars/all.yml` | Versions and the pod network range. Change them here |
| `ansible.cfg` | Ansible settings (which inventory file to use, no SSH host-key prompt) |
| `inventory.ini` | **Created by Terraform.** The list of server IPs. Not in Git |
| `banking-k8s.pem` | **Created by Terraform.** The SSH key. Not in Git. Never commit it |

## What the playbook does, in order

1. **All three servers:** turn swap off (Kubernetes requires it), set kernel options, install containerd (runs the containers), then install kubelet, kubeadm and kubectl.
2. **Control plane:** run `kubeadm init` to start the cluster, then install **Calico**. Calico is the pod network: it lets pods on different servers talk to each other.
3. **Workers:** run `kubeadm join` so they join the cluster.
4. **Wait** until Calico and all nodes report Ready.
5. **Copy the kubeconfig** (the cluster login file) to `~/.kube/config` on the build server, so `kubectl` and `helm` work from there.

## Settings in `group_vars/all.yml`

| Setting | Meaning |
|---|---|
| `k8s_minor` | Kubernetes version line (`1.36`) |
| `calico_version` | Calico release to install |
| `pod_cidr` | IP range for pods (`192.168.0.0/16`). It **must not overlap your VPC range**, or traffic breaks |

## Run by hand (after Terraform has run)

```
cd ansible
ansible-playbook --syntax-check k8s-cluster.yml   # check the playbook for mistakes
ansible-playbook k8s-cluster.yml                  # build the cluster
kubectl get nodes                                 # expect 2 nodes (1 control plane, 1 worker), all Ready
```

## Common problems

| Symptom | Likely cause |
|---|---|
| Ansible cannot connect | The nodes' security group must allow SSH from `ec2-sg-ci`, and `inventory.ini` and the `.pem` file must exist (Terraform makes both) |
| Playbook stops on the Calico range check | Calico's default range differs from `pod_cidr`. Make them match |
| Nodes stay NotReady | Calico is not up yet. Run `kubectl get tigerastatus` on the control plane |

## Start over

If a cluster build is half done and broken, the simplest fix is to destroy and recreate the three servers with Terraform (`terraform destroy`, then run the pipeline again).
