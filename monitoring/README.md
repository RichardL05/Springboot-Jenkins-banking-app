# monitoring/ — Prometheus and Grafana

**In one sentence:** installs the dashboards that show how healthy the cluster is.

**Runs after:** the app is deployed. It does not affect the app itself.

## What is this folder?

- **Prometheus** collects numbers (CPU, memory, pod counts) from the cluster every few seconds and stores them.
- **Grafana** draws those numbers as dashboards.

Both come from one ready-made Helm chart, `kube-prometheus-stack`. We do not write the chart ourselves. This folder holds only `values.yaml`, which changes a few of its default settings. Jenkins installs it in the "Helm monitoring" stage.

## What our settings change

| Setting | Why |
|---|---|
| Grafana on NodePort `30030` | The load balancer forwards port 3000 to this port, so you can open Grafana in a browser |
| Alertmanager off | Jenkins already emails build results, and this keeps the setup small |
| Prometheus keeps 2 days of data, on the pod's temporary disk | Enough for a demo. The data is **lost if the pod restarts** |
| Controller-manager, scheduler, etcd and kube-proxy scraping off | kubeadm makes them listen on localhost only, so Prometheus cannot reach them |
| Grafana admin password passed by Jenkins | Taken from the `grafana-admin-password` credential, never stored in Git |

## Open Grafana

1. Get the address: `terraform output alb_dns_name` (run in `infra/`).
2. Browse to `http://<that-address>:3000`.
3. Sign in as `admin` with the password stored in the Jenkins credential `grafana-admin-password`.
4. Open **Dashboards** and pick one, for example "Kubernetes / Compute Resources / Cluster".

## Check the settings before the first run

Helm **silently ignores** a setting that no longer exists in the chart, so a renamed key would not raise an error. Compare against the version you install:

```
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
helm show values prometheus-community/kube-prometheus-stack > /tmp/kps-values.yaml
grep -nE "^(alertmanager|kubeControllerManager|kubeScheduler|kubeEtcd|kubeProxy):" /tmp/kps-values.yaml
grep -nE "^grafana:|adminPassword|nodePort" /tmp/kps-values.yaml | head
```

Each `grep` should print at least one line. No output means that key is gone or renamed.

## Install by hand

```
helm upgrade --install monitoring prometheus-community/kube-prometheus-stack \
  --namespace monitoring --create-namespace \
  -f monitoring/values.yaml \
  --set-string grafana.adminPassword='<password>' \
  --wait --timeout 10m
```

## Check that it is running

```
kubectl get pods -n monitoring        # all pods should be Running
```

## Known limits

- Dashboards show cluster and node metrics. The banking app itself exposes only `/actuator/health`, so there are no app-level (JVM) metrics.
- Because there is no persistent disk, history is lost when the Prometheus pod restarts.
