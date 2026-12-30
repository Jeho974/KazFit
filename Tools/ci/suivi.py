#!/usr/bin/env python3
"""Attend la fin d'une exécution GitHub Actions et en montre les erreurs.
Usage : suivi.py [ci.yml|release.yml] [--sha SHA] [--images DOSSIER]"""
import base64, json, re, subprocess, sys, time, os
D = "repos/jeho974/kazfit/actions"
def gh(p, brut=False):
    r = subprocess.run(["gh", "api", p], capture_output=True, text=not brut)
    return r.stdout if brut else (json.loads(r.stdout) if r.returncode == 0 else {})
a = sys.argv[1:]
wf = a[0] if a and not a[0].startswith("--") else "ci.yml"
sha = a[a.index("--sha") + 1] if "--sha" in a else subprocess.run(["git", "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
img = a[a.index("--images") + 1] if "--images" in a else None
run = None
for _ in range(20):
    run = next(iter(gh(f"{D}/workflows/{wf}/runs?head_sha={sha}").get("workflow_runs", [])), None)
    if run: break
    time.sleep(6)
if not run: sys.exit("Aucune exécution pour " + sha)
vus = set()
while True:
    jobs = gh(f"{D}/runs/{run['id']}/jobs?per_page=50").get("jobs", [])
    for j in jobs:
        if j["status"] == "completed" and j["id"] not in vus:
            vus.add(j["id"])
            log = gh(f"{D}/jobs/{j['id']}/logs", brut=True).decode("utf-8", "replace")
            print(f"== {j['name']} : {j['conclusion']}", flush=True)
            if img and "Captures" in j["name"]:
                for m in re.finditer(r"@@IMG (\S+) (\S+)", log):
                    f = os.path.join(img, m[1].rsplit(".", 1)[0] + ".jpg"); os.makedirs(os.path.dirname(f), exist_ok=True)
                    open(f, "wb").write(base64.b64decode(m[2]))
            if j["conclusion"] == "cancelled":
                for x in gh(f"repos/jeho974/kazfit/check-runs/{j['id']}/annotations") or []: print("  ", x.get("message", "")[:200])
            if j["conclusion"] == "failure":
                l = [re.sub(r"^\S+Z ", "", x)[:330] for x in log.splitlines() if "@@IMG" not in x and re.search(r"error|failed|✘|ÉCHEC|Fatal|introuvable", x, re.I)]
                print("\n".join(dict.fromkeys(l[:170])), flush=True)
    if jobs and all(j["status"] == "completed" for j in jobs):
        run = gh(f"{D}/runs/{run['id']}")
        if run.get("status") == "completed":
            print("RÉSULTAT :", run["conclusion"], run["html_url"]); break
    time.sleep(15)
