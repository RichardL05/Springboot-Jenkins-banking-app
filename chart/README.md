# chart/ (Helm chart for the banking app)

Deploys the Spring Boot banking app to Kubernetes. Jenkins runs it in the "Deploy to Kubernetes (Helm)" stage.

## What it creates

| Template | Creates |
|---|---|
| `templates/deployment.yaml` | 1 replica, health probes on `/actuator/health`, runs as a non-root user |
| `templates/service.yaml` | NodePort `30080`, which the load balancer sends traffic to |
| `templates/secret.yaml` | Secret holding `DEMO_PASSWORD` |
| `templates/_helpers.tpl` | Shared names and labels |

## Values (`values.yaml`)

| Value | Set by |
|---|---|
| `image.repository` | Jenkins (your ECR repository) |
| `image.tag` | Jenkins (the commit ID) |
| `demoPassword` | Jenkins, from the `banking-demo-password` credential. Never put it in a file. |
| `imagePullSecretName` | Defaults to `ecr-pull`, which Jenkins creates on every run |

Keep `replicaCount: 1`. The app stores balances in memory, so two copies would show different data.

## Check the chart by hand

```
helm lint chart --set image.repository=x --set-string demoPassword=x
helm template banking-demo chart --set image.repository=x --set-string demoPassword=x
```

## Deploy by hand

```
helm upgrade --install banking-demo ./chart \
  --set image.repository=<account>.dkr.ecr.ap-south-1.amazonaws.com/banking-demo \
  --set image.tag=<commit-id> \
  --set-string demoPassword='<password>' \
  --wait --timeout 5m
```

## Roll back

```
helm history banking-demo
helm rollback banking-demo
```
