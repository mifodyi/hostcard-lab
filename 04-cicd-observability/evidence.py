"""Append the public GitHub job log for the current commit to this task's README."""
import json
import re
import subprocess
import time
import urllib.error
import urllib.request
from pathlib import Path


def git(*args):
    return subprocess.check_output(["git", *args], text=True).strip()


remote = git("remote", "get-url", "origin").rstrip("/").removesuffix(".git")
match = re.fullmatch(r"(?:https://github\.com/|git@github\.com:|ssh://git@github\.com/)([\w.-]+/[\w.-]+)", remote)
if not match:
    raise SystemExit("Cannot identify a public github.com repository from origin")
repo = match.group(1)
sha = git("rev-parse", "HEAD")


def api(path):
    url = f"https://api.github.com/repos/{repo}/actions/{path}"
    try:
        with urllib.request.urlopen(url, timeout=20) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        raise SystemExit(f"GitHub API {error.code}. Check public access and rate limit.")


for i in range(35):
    runs = api(f"workflows/hostcard.yml/runs?branch=main&head_sha={sha}&per_page=10")
    run = next((r for r in runs["workflow_runs"] if r["head_sha"] == sha
                and r["event"] in ("push", "workflow_dispatch")), None)
    if run:
        print(run["html_url"], run["status"], flush=True)
        if run["status"] == "completed":
            if run["conclusion"] != "success":
                raise SystemExit("STOP: " + run["conclusion"])
            break
    time.sleep(20)
else:
    raise SystemExit("No completed run yet. Repeat after the workflow finishes.")

jobs = api(f"runs/{run['id']}/attempts/{run['run_attempt']}/jobs")["jobs"]
job = next(j for j in jobs if j["name"] == "test-and-publish" and j["conclusion"] == "success")
steps = job["steps"]
if not any(s["name"] == "Publish tested image by commit and latest"
           and s["conclusion"] == "success" for s in steps):
    raise SystemExit("Publication has not been confirmed")
lines = ["## Журнал GitHub Actions", "",
         f"[Запуск {run['id']}, попытка {run['run_attempt']}]({job['html_url']})",
         "", f"Коммит `{sha}`, событие `{run['event']}`.", "",
         "```text", "UTC                  Result    Step"]
for step in steps:
    lines.append(f"{step['completed_at']} {step['conclusion']:<9} {step['name']}")
lines += ["```", ""]
readme = Path(__file__).with_name("README.md")
marker = "<!-- github-job-log -->"
current = readme.read_text(encoding="utf-8")
if marker not in current:
    raise SystemExit("README marker missing, no file changed")
readme.write_text(current.split(marker)[0] + marker + "\n" + "\n".join(lines), encoding="utf-8")
print("OK: successful GitHub Actions job recorded in", readme)
