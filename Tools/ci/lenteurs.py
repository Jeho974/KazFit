#!/usr/bin/env python3
"""Mesure les lenteurs de KazFit pendant les tests d'interface.
lenteurs.py surveiller        relève la pile du fil principal quand il calcule ou attend sans rendre la main
lenteurs.py etapes JOURNAL    liste les étapes de test de plus de 8 secondes"""
import re, subprocess, sys, time

def analyser(texte):
    """Part occupée du fil principal, et fonctions les plus présentes dans sa pile."""
    fil, actif = [], False
    for l in texte.splitlines():
        if re.match(r"\s+\d+ Thread_", l):
            actif = "main-thread" in l
        elif l.startswith("Total number in stack"):
            break
        if actif: fil.append(l)
    if not fil: return 0, []
    total = int(re.search(r"\d+", fil[0])[0])
    # Au repos, le fil attend dans la boucle d'événements. Toute autre attente bloque l'interface.
    attente = 0
    for l in fil:
        if m := re.match(r"[\s+!:|]*(\d+) (?:__CFRunLoopServiceMachPort)\b", l): attente += int(m[1])
    vus = {}
    for l in fil[1:]:
        m = re.match(r"[\s+!:|]*(\d+) (.+?)\s+\(in ([^)]+)\)", l)
        if m and (m[3].startswith("KazFit") or int(m[1]) > total * 0.3):
            k = f"{m[3]} : {m[2][:150]}"
            vus[k] = max(vus.get(k, 0), int(m[1]))
    tri = sorted(vus.items(), key=lambda x: (not x[0].startswith("KazFit"), -x[1]))
    app = [x for x in tri if x[0].startswith("KazFit")][:14]
    return 100 * max(0, total - attente) // max(1, total), app + [x for x in tri if not x[0].startswith("KazFit")][-10:]

def surveiller():
    releves, passages, bloques = 0, 0, 0
    while releves < 25:
        time.sleep(8)
        pid = subprocess.run(["pgrep", "-x", "KazFit"], capture_output=True, text=True).stdout.split()
        if not pid: continue
        r = subprocess.run(["sample", pid[-1], "1", "20", "-mayDie"], capture_output=True, text=True, errors="replace")
        occupe, l = analyser(r.stdout)
        passages += 1
        # La sonde dit qu'elle travaille : sans cela, son silence ne prouverait rien.
        if passages in (1, 10) or passages % 50 == 0: print(f"SONDE relevé {passages}, fil principal occupé à {occupe} %{'' if l else ', pile illisible : ' + (r.stderr or r.stdout)[:200]}", flush=True)
        bloques = bloques + 1 if occupe >= 80 else 0
        if bloques < 2: continue
        releves += 1
        print(f"LENTEUR {time.strftime('%H:%M:%S')} fil principal occupé à {occupe} %, {bloques} relevés de suite", flush=True)
        for k, n in l: print(f"   {n:5} {k}", flush=True)

def etapes(f):
    avant = None
    for l in open(f, encoding="utf-8", errors="replace"):
        m = re.match(r"\s+t =\s+([\d.]+)s (.*)", l)
        if not m: avant = None if "started" in l else avant; continue
        t = float(m[1])
        if avant and t - avant[0] > 8: print(f"ÉTAPE LENTE {t - avant[0]:6.1f} s à t={avant[0]:.0f} : {avant[1][:150]}")
        avant = (t, m[2].strip())

if __name__ == "__main__":
    surveiller() if sys.argv[1] == "surveiller" else etapes(sys.argv[2])
