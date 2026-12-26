#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
sudo -v
k() { sudo k3s kubectl "$@"; }
tools="$HOME/hostcard-tools/hostcard-1.37.4"
helm="$tools/linux-amd64/helm"
test -x "$helm" || { echo "STOP: run task 3 first"; exit 1; }
k -n card rollout status deployment/hostcard --timeout=90s
k -n kube-system rollout status deployment/traefik --timeout=90s
echo "1/3 - Prometheus and Grafana"
version=96.10.0
file="kube-prometheus-stack-$version.tgz"
sha=ab5379d8bac909799afe39aff202581e122d012eb65e751ed8fd3ea263a34f27
if ! echo "$sha  $tools/$file" | sha256sum -c - >/dev/null 2>&1; then
    curl -fsSL --retry 3 --connect-timeout 15 --max-time 180 -o "$tools/$file.part" \
      "https://github.com/prometheus-community/helm-charts/releases/download/kube-prometheus-stack-$version/$file"
    echo "$sha  $tools/$file.part" | sha256sum -c -
    mv "$tools/$file.part" "$tools/$file"
fi
if ! sudo "$helm" --kubeconfig /etc/rancher/k3s/k3s.yaml upgrade --install obs "$tools/$file" \
    -n obs --create-namespace -f values.yaml --wait=legacy --timeout 12m; then
    k -n obs get pods,jobs -o wide
    k -n obs get events --sort-by=.metadata.creationTimestamp | tail -n 12
    exit 1
fi
echo "2/3 - ServiceMonitor, HTTP probe, alert rules and dashboard"
k apply -f monitor.yaml -f rules.yaml
k -n obs create configmap hostcard-dashboard --from-file=hostcard.json=dashboard.json --dry-run=client -o yaml |
    k label --local -f - grafana_dashboard=1 -o yaml |
    k apply -f -
k -n obs get pods,svc
echo "3/3 - Live checks and sample HTTP requests"
python3 check.py
