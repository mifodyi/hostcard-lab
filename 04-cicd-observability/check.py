import json
import math
import subprocess
import time
import urllib.parse
import urllib.request
from pathlib import Path


def kubectl(*args):
    return subprocess.check_output(
        ["sudo", "k3s", "kubectl", *args], text=True, timeout=20
    ).strip()


def service(name, port):
    ip = kubectl("-n", "obs", "get", "svc", name, "-o", "jsonpath={.spec.clusterIP}")
    return f"http://{ip}:{port}"


http = urllib.request.build_opener(urllib.request.ProxyHandler({}))


def get(url):
    with http.open(url, timeout=4) as response:
        return response.read()


def query(expr):
    url = prom + "/api/v1/query?" + urllib.parse.urlencode({"query": expr})
    result = json.loads(get(url))
    if result["status"] != "success":
        raise ValueError("Prometheus query failed")
    return [float(row["value"][1]) for row in result["data"]["result"]]


prom = service("obs-kube-prometheus-stack-prometheus", 9090)
grafana = service("obs-grafana", 80)
node = kubectl("get", "nodes", "-o", 'jsonpath={.items[0].status.addresses[?(@.type=="InternalIP")].address}')
dashboard = json.loads(Path(__file__).with_name("dashboard.json").read_text(encoding="utf-8"))
names = {"HostcardTargetDown", "HostcardNotReady"}
end = time.monotonic() + 300
last = None
while time.monotonic() < end:
    try:
        if b"Hostname: hostcard-" not in get(f"http://{node}:30080/"):
            raise ValueError("unexpected response from Traefik")
        if json.loads(get(grafana + "/api/health"))["database"] != "ok":
            raise ValueError("Grafana database unavailable")
        groups = json.loads(get(prom + "/api/v1/rules?type=alert"))["data"]["groups"]
        active = {r["name"] for g in groups for r in g["rules"]
                  if r.get("health") == "ok" and r.get("state") == "inactive"}
        missing = sorted(names - active)
        values = []
        for panel in dashboard["panels"]:
            points = query(panel["targets"][0]["expr"])
            values.append(points)
            if not points or not all(math.isfinite(x) for x in points):
                missing.append(panel["title"])
        if values[0] != [1] or values[1] != [3]:
            missing.append("health=1, ready=3")
        if len(values[5]) != 3:
            missing.append("memory for 3 pods")
        if not missing:
            break
        message = ", ".join(missing)
    except (OSError, ValueError, KeyError) as error:
        message = str(error)
    if message != last:
        print("Waiting:", message, flush=True)
        last = message
    time.sleep(4)
else:
    print(kubectl("-n", "obs", "get", "pods", "-o", "wide"))
    raise SystemExit(f"STOP: {last}")

deployed = kubectl("-n", "obs", "exec", "deploy/obs-grafana", "-c",
                   "grafana-sc-dashboard", "--", "python", "-c",
                   "print(open('/tmp/dashboards/hostcard.json', encoding='utf-8').read())")
if json.loads(deployed) != dashboard:
    raise SystemExit("STOP: dashboard on the Grafana volume differs from dashboard.json")
for panel, points in zip(dashboard["panels"], values):
    print(panel["title"], [round(value, 3) for value in points])
print("OK: Prometheus + Grafana | 6 panels | 2 rules | 3/3")
