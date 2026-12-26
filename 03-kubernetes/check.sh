#!/usr/bin/env bash
set -euo pipefail
k() { sudo k3s kubectl "$@"; }
k get nodes
k -n card rollout status deployment/hostcard --timeout=120s
k -n card get pods,svc,ingress -o wide
k -n card get endpointslices -l kubernetes.io/service-name=hostcard
test "$(k -n card get deployment hostcard -o jsonpath='{.status.readyReplicas}')" = 3
test "$(k -n card get service hostcard -o jsonpath='{.spec.type}')" = ClusterIP
ip=$(k get nodes -o 'jsonpath={.items[0].status.addresses[?(@.type=="InternalIP")].address}')
author=$(k -n card get configmap hostcard-config -o jsonpath='{.data.AUTHOR}')
test -n "$ip" || { echo "STOP: missing node IP"; exit 1; }
test -n "$author" || { echo "STOP: missing AUTHOR"; exit 1; }
url="http://$ip:30080"
health=$(curl --noproxy '*' -fsS --retry 8 --retry-all-errors --retry-delay 2 --max-time 5 "$url/health")
echo "Traefik /health $health"
python3 -c 'import json,sys; sys.exit(json.load(sys.stdin).get("status") != "ok")' <<<"$health"
page=$(curl --noproxy '*' -fsS --max-time 8 "$url/")
printf '%s\n' "$page"
escaped=$(python3 -c 'import html,sys; print(html.escape(sys.argv[1]))' "$author")
if [[ "$page" != *"Hostname: hostcard-"* || "$page" != *"Author: $escaped<"* ]]; then
    echo "STOP: unexpected application response"
    exit 1
fi
if [ -f "$(dirname "$0")/../02-ansible/check.sh" ]; then
    bash "$(dirname "$0")/../02-ansible/check.sh"
fi
echo "OK: Kubernetes 3/3 -> $url/"
