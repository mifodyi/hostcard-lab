#!/usr/bin/env bash
set -euo pipefail
cd "${RUNNER_TEMP:?Run in GitHub Actions}"
curl -fsSL --retry 3 https://get.helm.sh/helm-v4.3.3-linux-amd64.tar.gz -o helm.tgz
echo '6cdf79e68da335e67f615c89c9ff090ff4733dbfef5ee8fd5f93ffbdd7460656  helm.tgz' | sha256sum -c -
tar -xzf helm.tgz linux-amd64/helm
curl -fsSL --retry 3 https://github.com/kubernetes-sigs/kind/releases/download/v0.33.0/kind-linux-amd64 -o linux-amd64/kind
echo 'aee6151561422756b764a4ae28e7f44cda5af5a9eead3cc9985112b1de8d8e0d  linux-amd64/kind' | sha256sum -c -
chmod +x linux-amd64/kind
echo "$PWD/linux-amd64" >> "$GITHUB_PATH"
