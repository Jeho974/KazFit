#!/usr/bin/env python3
"""Extrait les captures d'un résultat Xcode et en imprime une version réduite dans le journal."""
import base64, json, os, re, shutil, subprocess, sys
src, dst = sys.argv[1:3]
brut = dst + "/brut"
os.makedirs(brut, exist_ok=True)
neuves = set()
subprocess.run(["xcrun", "xcresulttool", "export", "attachments", "--path", src, "--output-path", brut], check=True, capture_output=True)
for t in json.load(open(brut + "/manifest.json")):
    for a in t["attachments"]:
        n = re.sub(r"_\d+_[0-9A-F-]{36}", "", a["suggestedHumanReadableName"])
        if re.match(r"\d\d-", n):
            shutil.copy(f"{brut}/{a['exportedFileName']}", f"{dst}/{n}")
            neuves.add(n)
shutil.rmtree(brut)
for f in sorted(neuves):
    subprocess.run(["sips", "-s", "format", "jpeg", "-s", "formatOptions", "60", "--resampleWidth", "440", f"{dst}/{f}", "--out", "/tmp/k.jpg"], check=True, capture_output=True)
    print("@@IMG", os.path.basename(dst) + "/" + f, base64.b64encode(open("/tmp/k.jpg", "rb").read()).decode(), flush=True)
