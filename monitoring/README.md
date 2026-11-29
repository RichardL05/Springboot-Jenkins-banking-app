# monitoring/ (Prometheus and Grafana)

`values.yaml` holds the settings for the community Helm chart `kube-prometheus-stack`. Jenkins installs or upgrades it in the "Helm monitoring" stage.

## What the settings do

- Grafana is exposed on NodePort `30030`. The load balancer forwards port 3000 to it.
- Alertmanager is off. Jenkins already emails build results.
- Prometheus keeps 2 days of data on the pod's temporary disk. The data is lost if the pod restarts.
- The controller-manager, scheduler, etcd and kube-proxy scrape targets are off, because kubeadm binds them to localhost and Prometheus cannot reach them.
- The Grafana admin password is passed by Jenkins from the `grafana-admin-password` credential.

## Open Grafana

`http://<alb-address>:3000` (address from `terraform output alb_dns_name`). Sign in with the chart's default admin user and the password you stored in Jenkins.

## Check the keys before the first run

Helm silently ignores a key that no longer exists, so compare against the chart version you install:

```
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
helm show values prometheus-community/kube-prometheus-stack > /tmp/kps-values.yaml
grep -nE "^(alertmanager|kubeControllerManager|kubeScheduler|kubeEtcd|kubeProxy):" /tmp/kps-values.yaml
grep -nE "^grafana:|adminPassword|nodePort" /tmp/kps-values.yaml | head
```

## Install by hand

```
helm upgrade --install monitoring prometheus-community/kube-prometheus-stack \
  --namespace monitoring --create-namespace \
  -f monitoring/values.yaml \
  --set-string grafana.adminPassword='<password>' \
  --wait --timeout 10m
```
