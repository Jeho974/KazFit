#!/usr/bin/env python3
"""Contrôle les données embarquées : identifiants, références, champs obligatoires, couverture. Sort en erreur au premier défaut."""
import collections, json, pathlib, re, sys
R = pathlib.Path(__file__).resolve().parent.parent / "Packages/KazFitCore/Sources/KazFitCore/Resources"
ko = []
def lire(n):
    p = R / (n + ".json")
    return json.load(open(p)) if p.exists() else []
eq, ex, pr, ro = map(lire, ("materiel", "exercices", "programmes", "routines"))
def uniques(l, nom):
    for i, n in collections.Counter(x["id"] for x in l).items():
        if n > 1: ko.append(f"{nom} : identifiant en double {i}")
        if not re.fullmatch(r"[a-z0-9_]+", i): ko.append(f"{nom} : identifiant invalide {i}")
uniques(eq, "matériel"); uniques(ex, "exercices"); uniques(ro, "routines")
E, X = {e["id"] for e in eq}, {x["id"]: x for x in ex}
SCHEMAS = set("pousseeH pousseeV tirageH tirageV genou fente hanche tronc isolationHaut isolationBas porte explosif cardio mobilite".split())
MUSCLES = set("pectoraux deltAvant deltLateral deltArriere trapezes dorsaux milieuDos lombaires biceps triceps avantBras abdominaux obliques flechisseurs fessiers quadriceps ischios adducteurs abducteurs mollets tibial cou".split())
ZONES = set("epaule coude poignet cou basDuDos hanche genou cheville".split())
POSES = set(json.load(open(R.parents[4] / "App/Resources/dessins.json"))["poses"])
for x in ex:
    i = x["id"]
    if x.get("animation") and x["animation"] not in POSES: ko.append(f"{i} : animation inconnue {x['animation']}")
    for c in ("nom", "nomEN", "muscles", "etapes", "respiration", "erreurs", "securite", "schema", "mesure"):
        if not x.get(c): ko.append(f"{i} : champ vide {c}")
    if len(x["etapes"]) < 3: ko.append(f"{i} : moins de 3 étapes")
    if len(x["erreurs"]) < 2: ko.append(f"{i} : moins de 2 erreurs fréquentes")
    if x["schema"] not in SCHEMAS or x["mesure"] not in ("charge", "reps", "duree", "distance", "assistance") or x["niveau"] not in (1, 2, 3): ko.append(f"{i} : valeur inconnue")
    if set(x["muscles"] + x["secondaires"]) - MUSCLES or set(x["zones"]) - ZONES: ko.append(f"{i} : muscle ou zone inconnu")
    if set(x["muscles"]) & set(x["secondaires"]): ko.append(f"{i} : muscle principal et secondaire")
    for m in sum(x["materiel"], []):
        if m not in E: ko.append(f"{i} : équipement inconnu {m}")
    for c in ("plusFacile", "plusDifficile", "equivalents"):
        for j in x[c]:
            if j not in X or j == i: ko.append(f"{i} : référence {c} invalide {j}")
    if set(x["plusFacile"]) & set(x["plusDifficile"]): ko.append(f"{i} : à la fois plus facile et plus difficile")
    t = " ".join(x["etapes"] + x["erreurs"] + [x["securite"], x["respiration"], x["nom"]])
    if "'" in t or "  " in t: ko.append(f"{i} : apostrophe droite ou double espace")
for n, c in collections.Counter(x["nom"] for x in ex).items():
    if c > 1: ko.append(f"nom en double : {n}")
couverts = {m for x in ex for m in sum(x["materiel"], [])}
if E - couverts: ko.append("équipements sans exercice : " + ", ".join(sorted(E - couverts)))
if len(ex) < 350: ko.append(f"{len(ex)} exercices, 350 requis")
principaux = collections.Counter(m for x in ex for m in x["muscles"])
for m in MUSCLES - {"cou", "tibial"}:
    if principaux[m] < 5: ko.append(f"muscle peu couvert : {m} ({principaux[m]})")
for s in ("pousseeH", "pousseeV", "tirageH", "tirageV", "genou", "fente", "hanche", "tronc"):
    if s != "tirageV" and not any(x["schema"] == s and not x["materiel"] for x in ex): ko.append(f"aucun exercice sans matériel pour {s}")
if pr:
    if len(pr) < 20: ko.append(f"{len(pr)} programmes, 20 requis")
    if len({p["modele"] for p in pr}) != len(pr) or len({p["nom"] for p in pr}) != len(pr): ko.append("programmes en double")
    for p in pr:
        if not p["semaines"]: ko.append(f"{p['modele']} : vide")
        for s in p["semaines"]:
            for j in s["jours"]:
                if not (j["blocs"] or j.get("plan") or j.get("routine")): ko.append(f"{p['modele']} : jour vide {j['nom']}")
                if j.get("routine") and j["routine"] not in {r["id"] for r in ro}: ko.append(f"{p['modele']} : routine inconnue {j['routine']}")
                for b in j["blocs"]:
                    for q in b["prescriptions"]:
                        if q["exerciceID"] not in X: ko.append(f"{p['modele']} : exercice inconnu {q['exerciceID']}")
                        elif X[q["exerciceID"]]["mesure"] == "duree" and not q["cible"].get("duree"): ko.append(f"{p['modele']} : durée absente pour {q['exerciceID']}")
                        if not 1 <= q["series"] <= 12: ko.append(f"{p['modele']} : séries {q['series']}")
for r in ro:
    for e in r["etapes"]:
        if e["exerciceID"] not in X: ko.append(f"routine {r['id']} : exercice inconnu {e['exerciceID']}")
print(f"{len(eq)} équipements, {len(ex)} exercices, {len(pr)} programmes, {len(ro)} routines")
print("Répartition :", dict(collections.Counter(x["schema"] for x in ex)), "niveaux", dict(collections.Counter(x["niveau"] for x in ex)))
if ko: print("\n".join("ERREUR " + k for k in ko)); sys.exit(1)
print("Données valides")
