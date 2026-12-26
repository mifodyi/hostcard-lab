#!/usr/bin/env bash
set -euo pipefail

http() {
    curl -fsS --max-time 8 "$1"
}

for n in 1 2 3
do
    url="http://127.0.0.1:$((8080+n))"
    page=$(http "$url/")
    if [[ "$page" != *"Hostname: web$n<"* ]]
    then
        echo "Unexpected reply on $url"
        exit 1
    fi
    health=$(http "$url/health")
    echo "web$n $url/health $health"
done

echo "Nginx /health"
http 'http://127.0.0.1/health'
echo

results=()
for i in {1..9}
do
    page=$(http 'http://127.0.0.1/')
    if [[ "$page" =~ Hostname:[[:space:]](web[123])\< ]]
    then
        results+=("${BASH_REMATCH[1]}")
    else
        echo "Unexpected page from Nginx"
        exit 1
    fi
done
printf '%s\n' "${results[@]}" | sort | uniq -c
for n in 1 2 3
do
    if [[ " ${results[*]} " != *" web$n "* ]]
    then
        echo "Missing web$n in the responses"
        exit 1
    fi
done
echo "OK: Nginx -> web1, web2, web3"
