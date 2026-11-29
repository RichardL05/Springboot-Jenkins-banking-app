# chart/ — Helm chart for the banking app

**In one sentence:** one command that puts the banking app on the Kubernetes cluster.

**Runs after:** `ansible/` (the cluster must exist) and the image push to ECR.

## What is this folder?

**Helm** is the package manager for Kubernetes. A *chart* is a package: a set of Kubernetes templates plus a few settings. Instead of applying several YAML files by hand, one command installs or upgrades the whole app. Jenkins runs it in the "Deploy to Kubernetes (Helm)" stage.

## What it creates

| Template | Creates |
|---|---|
| `templates/deployment.yaml` | Runs the app: 1 copy, health checks on `/actuator/health`, runs as a non-root user |
| `templates/service.yaml` | NodePort `30080`. The load balancer sends traffic to this port |
| `templates/secret.yaml` | A Secret that holds the app login password (`DEMO_PASSWORD`) |
| `templates/_helpers.tpl` | Shared names and labels used by the other templates |
| `Chart.yaml` | Chart name and version |
| `values.yaml` | Default settings |

## Settings (`values.yaml`) and who fills them

| Setting | Filled by |
|---|---|
| `image.repository` | Jenkins: your ECR repository address |
| `image.tag` | Jenkins: the Git commit ID, so every build has its own image |
| `demoPassword` | Jenkins, from the `banking-demo-password` credential. **Never write it in a file** |
| `imagePullSecretName` | Defaults to `ecr-pull`, a login secret Jenkins refreshes on every run |

Keep `replicaCount: 1`. The app keeps balances in memory, so two copies would show different data.

## Check the chart by hand

```
helm lint chart --set image.repository=x --set-string demoPassword=x       # look for mistakes
helm template banking-demo chart --set image.repository=x --set-string demoPassword=x   # print the final YAML
```

## Deploy by hand

```
helm upgrade --install banking-demo ./chart \
  --set image.repository=<account>.dkr.ecr.ap-south-1.amazonaws.com/banking-demo \
  --set image.tag=<commit-id> \
  --set-string demoPassword='<password>' \
  --wait --timeout 5m
```

`upgrade --install` means "install if new, upgrade if it already exists". `--wait` makes Helm wait until the pod is healthy.

## See what is running, and roll back

```
helm list
kubectl get pods -l app.kubernetes.io/name=banking-demo
helm history banking-demo      # every release so far
helm rollback banking-demo     # go back to the previous release
```

## Common problems

| Symptom | Likely cause |
|---|---|
| Pod stuck in `ImagePullBackOff` | The `ecr-pull` secret is missing or older than 12 hours. Run the pipeline again |
| `demoPassword is required` | You did not pass `--set-string demoPassword=...` |
| Pod restarts repeatedly | Check `kubectl logs <pod>` and `kubectl describe pod <pod>` |
