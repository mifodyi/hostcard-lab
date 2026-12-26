#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
test -s lab.yaml || { echo "STOP: lab.yaml is missing"; exit 1; }
test "$(uname -m)" = x86_64 || { echo "This bundle requires x86_64"; exit 1; }
sudo -v

tools="$HOME/hostcard-tools/hostcard-1.37.4"
mkdir -p "$tools"
get_verified() {
    local url="$1" file="$2" sha="$3"
    if ! echo "$sha  $file" | sha256sum -c - >/dev/null 2>&1; then
        curl -fsSL --retry 3 --connect-timeout 15 --max-time 240 -o "$file.part" "$url"
        echo "$sha  $file.part" | sha256sum -c -
        mv "$file.part" "$file"
    fi
}

echo "1/4 - Helm and chart"
get_verified 'https://get.helm.sh/helm-v4.3.3-linux-amd64.tar.gz' "$tools/helm.tgz" 6cdf79e68da335e67f615c89c9ff090ff4733dbfef5ee8fd5f93ffbdd7460656
tar -xzf "$tools/helm.tgz" -C "$tools" linux-amd64/helm
helm="$tools/linux-amd64/helm"
"$helm" lint 03-kubernetes/chart -n card -f lab.yaml --strict

echo "2/4 - K3s and Traefik"
if ! command -v k3s >/dev/null; then
    get_verified 'https://raw.githubusercontent.com/k3s-io/k3s/v1.37.4%2Bk3s1/install.sh' "$tools/install.sh" ed01f89fd977bf20ac1516bbebf8370bf3ddbaa55dac8aba610956a4c78cc00b
    sudo env INSTALL_K3S_VERSION='v1.37.4+k3s1' sh "$tools/install.sh" server --disable=servicelb
elif ! sudo systemctl is-active --quiet k3s; then
    sudo systemctl start k3s
fi
k() { sudo k3s kubectl "$@"; }
for i in {1..60}; do
    if k get crd helmchartconfigs.helm.cattle.io >/dev/null 2>&1 && [ -n "$(k get nodes -o name)" ]; then break; fi
    sleep 2
done
k get crd helmchartconfigs.helm.cattle.io >/dev/null
k wait --for=condition=Ready nodes --all --timeout=180s
k apply -f 03-kubernetes/traefik.yaml
for i in {1..90}; do
    port=$(k -n kube-system get service traefik -o 'jsonpath={.spec.ports[?(@.name=="web")].nodePort}' 2>/dev/null || true)
    if [ "$port" = 30080 ]; then break; fi
    sleep 3
done
if [ "$port" != 30080 ]; then
    k -n kube-system get pods,svc,jobs
    echo "STOP: Traefik has not opened NodePort 30080"
    exit 1
fi
k -n kube-system rollout status deployment/traefik --timeout=180s

echo "3/4 - Hostcard"
if ! sudo "$helm" --kubeconfig /etc/rancher/k3s/k3s.yaml upgrade --install hostcard 03-kubernetes/chart -n card --create-namespace -f lab.yaml --wait --timeout 5m; then
    k -n card get pods -o wide
    k -n card get events --sort-by=.metadata.creationTimestamp | tail -n 12
    exit 1
fi
echo "4/4 - HTTP through Traefik"
bash 03-kubernetes/check.sh
