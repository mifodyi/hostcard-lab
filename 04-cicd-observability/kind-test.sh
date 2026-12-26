#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export KUBECONFIG="${RUNNER_TEMP:?Run in GitHub Actions}/hostcard-kind.yaml"
name=hostcard-ci
trap 'kind delete cluster --name "$name"' EXIT
kind create cluster --name "$name" --wait 150s \
    --image kindest/node:v1.37.0@sha256:a1ed56cfb0e7b93589bdf97c8cd566405a265939e3620fc4f5de89adff580ae5
kind load docker-image hostcard:ci --name "$name"
helm upgrade --install hostcard 03-kubernetes/chart -n card --create-namespace \
    -f lab.yaml --set-string image=hostcard:ci --set-string author=CI --wait --timeout 4m
kubectl -n card rollout status deployment/hostcard --timeout=90s
kubectl -n card get pods,svc,ingress
test "$(kubectl -n card get deployment hostcard -o jsonpath='{.status.readyReplicas}')" = 3
path=/api/v1/namespaces/card/services/http:hostcard:http/proxy
for attempt in {1..15}; do
    if page=$(kubectl get --raw "$path/") && [[ "$page" == *"Author: CI<"* ]]; then
        echo 'OK: kind 3/3 and Service HTTP'
        exit 0
    fi
    sleep 2
done
echo 'Service did not return AUTHOR=CI'
exit 1
