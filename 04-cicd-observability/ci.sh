#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
helm=helm
d=(docker)
if [ "${GITHUB_ACTIONS:-}" != true ]; then
    installed="$HOME/hostcard-tools/hostcard-1.37.4/linux-amd64/helm"
    if [ -x "$installed" ]; then helm="$installed"; fi
    if ! docker info >/dev/null 2>&1; then d=(sudo docker); fi
fi
"$helm" lint 03-kubernetes/chart -n card -f lab.yaml --strict
"$helm" template hostcard 03-kubernetes/chart -n card -f lab.yaml >/dev/null
"${d[@]}" build -t hostcard:ci 01-application
id=$("${d[@]}" run -d --rm -e AUTHOR=CI -p 127.0.0.1::8080 hostcard:ci)
trap '"${d[@]}" stop "$id" >/dev/null 2>&1 || true' EXIT
addr=$("${d[@]}" port "$id" 8080/tcp)
url="http://$addr"
health=$(curl --noproxy '*' -fsS --max-time 4 --retry 12 --retry-all-errors --retry-delay 1 "$url/health")
python3 -c 'import json,sys; sys.exit(json.load(sys.stdin).get("status") != "ok")' <<<"$health"
page=$(curl --noproxy '*' -fsS --max-time 5 "$url/")
for part in 'Hostname: ' 'IP: ' 'Author: CI<'; do
    [[ "$page" == *"$part"* ]] || { echo "Missing $part"; exit 1; }
done
echo 'OK: Helm + Docker + /health + AUTHOR'
