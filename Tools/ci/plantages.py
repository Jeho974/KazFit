#!/usr/bin/env python3
"""Affiche les rapports de plantage de KazFit créés depuis un instant donné. Code 1 s'il y en a.
Usage : plantages.py SECONDES_UNIX [DOSSIER]"""
import glob, json, os, sys
depuis = float(sys.argv[1])
dossier = sys.argv[2] if len(sys.argv) > 2 else os.path.expanduser("~/Library/Logs/DiagnosticReports")
l = [f for f in glob.glob(dossier + "/**/KazFit*.ips", recursive=True) if os.path.getmtime(f) >= depuis and "KazFitUITests" not in os.path.basename(f)]
for f in sorted(l):
    print("PLANTAGE", os.path.basename(f))
    try:
        r = json.loads(open(f, encoding="utf-8", errors="replace").read().split("\n", 1)[1])
        for k in ("exception", "termination", "asi"):
            if r.get(k): print("  ", k, json.dumps(r[k], ensure_ascii=False)[:900])
        images = r.get("usedImages", [])
        for t in r.get("threads", []):
            if not t.get("triggered"): continue
            for c in t.get("frames", [])[:30]:
                i = c.get("imageIndex", -1)
                print("   ", images[i].get("name", "?") if 0 <= i < len(images) else "?", c.get("symbol", hex(c.get("imageOffset", 0))), c.get("sourceFile", ""), c.get("sourceLine", ""))
    except Exception as e:
        print("   illisible :", e)
sys.exit(1 if l else 0)
