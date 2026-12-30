#!/usr/bin/env python3
"""Construit les JSON embarqués à partir des fichiers texte de Tools/contenu."""
import json, pathlib, re, sys
ICI = pathlib.Path(__file__).resolve().parent
SORTIE = ICI.parent.parent / "Packages/KazFitCore/Sources/KazFitCore/Resources"
MUSCLES = dict(pec="pectoraux", da="deltAvant", dl="deltLateral", dp="deltArriere", tra="trapezes", gd="dorsaux", mid="milieuDos", lom="lombaires",
               bi="biceps", tri="triceps", ab="avantBras", abd="abdominaux", obl="obliques", flex="flechisseurs", fes="fessiers", qua="quadriceps",
               isc="ischios", add="adducteurs", abdu="abducteurs", mol="mollets", tib="tibial", cou="cou")
CATEGORIES = dict(sans="sans", charges="charges", bancs="bancs", petit="petit", machinesHaut="machinesHaut", machinesBas="machinesBas", cardio="cardio", fonctionnel="fonctionnel")
MESURES = dict(c="charge", r="reps", d="duree", m="distance", a="assistance")
SOUFFLE = dict(
    pousseeH="Inspirez en descendant la charge ou le corps, soufflez en poussant.", pousseeV="Inspirez en bas, soufflez en poussant vers le haut.",
    tirageH="Soufflez en tirant, inspirez en revenant.", tirageV="Soufflez en tirant, inspirez en remontant les bras ou en redescendant.",
    genou="Inspirez en descendant, soufflez en remontant.", fente="Inspirez en descendant, soufflez en remontant.",
    hanche="Inspirez avant de descendre, soufflez en tendant les hanches.", tronc="Soufflez pendant l’effort, sans bloquer la respiration.",
    isolationHaut="Soufflez en contractant, inspirez en revenant.", isolationBas="Soufflez en contractant, inspirez en revenant.",
    porte="Respirez régulièrement, ventre serré.", explosif="Inspirez en vous préparant, soufflez au moment de l’effort.",
    cardio="Respirez régulièrement, sans apnée.", mobilite="Respirez lentement par le nez et relâchez à l’expiration.")
SECURITE = dict(
    pousseeH="Gardez les poignets droits et arrêtez avant de perdre la position des épaules.", pousseeV="Ne poussez pas derrière la nuque et arrêtez en cas de pincement à l’épaule.",
    tirageH="Gardez le dos long : si la posture se perd, allégez.", tirageV="Contrôlez toujours la descente pour ménager épaules et coudes.",
    genou="Descendez seulement aussi bas que le dos et les talons restent en place.", fente="Placez-vous près d’un appui si l’équilibre est difficile.",
    hanche="Arrêtez la série dès que le bas du dos s’arrondit.", tronc="Une gêne dans le bas du dos signale qu’il faut réduire l’amplitude ou la durée.",
    isolationHaut="Restez léger et lent : ces articulations n’aiment pas les à-coups.", isolationBas="Mouvement lent et sans douleur articulaire.",
    porte="Zone dégagée, chaussures fermées, charges reposées en pliant les jambes.", explosif="À faire bien échauffé, en début de séance, et à arrêter dès que la technique baisse.",
    cardio="Commencez doucement. Arrêtez en cas de douleur thoracique, de malaise ou d’essoufflement anormal.", mobilite="Étirement léger, jamais douloureux, sans rebond.")

def liste(s): return [x.strip() for x in s.split(",") if x.strip()]
def points(s): return [x.strip() for x in s.split(" / ") if x.strip()]

def materiel():
    r, cat = [], None
    for l in (ICI / "materiel.txt").read_text().splitlines():
        if not l.strip() or l.startswith("#"): continue
        if m := re.match(r"\[(\w+)\]", l): cat = CATEGORIES[m[1]]; continue
        c = [x.strip() for x in l.split("|")]
        e = dict(id=c[0], nom=c[1], icone=c[2], categorie=cat, charge=c[3] if len(c) > 3 and c[3] else "aucune")
        if len(c) > 4 and c[4]: e["poidsVide"] = float(c[4])
        r.append(e)
    return r

def exercices():
    r, e = [], None
    for f in sorted(ICI.glob("exercices-*.txt")):
        for n, l in enumerate(f.read_text().splitlines(), 1):
            if not l.strip() or l.startswith("#"): continue
            try:
                if re.match(r"[a-z0-9_]+ \|", l):
                    c = [x.strip() for x in l.split("|")] + [""] * 4
                    opt = c[8].split()
                    e = dict(id=c[0], nom=c[1], nomEN=c[2], alias=liste(c[3]), muscles=[MUSCLES[m] for m in liste(c[4])], secondaires=[MUSCLES[m] for m in liste(c[5])],
                             materiel=[[y.strip() for y in x.split("/")] for x in c[6].split("+") if x.strip()], schema=c[7], niveau=int(opt[0]),
                             mesure=MESURES[opt[1]], unilateral="u" in opt[2:], zones=liste(c[9]), etapes=[], erreurs=[], respiration=SOUFFLE[c[7]],
                             securite=SECURITE[c[7]], plusFacile=[], plusDifficile=[], equivalents=[])
                    if c[10]: e["animation"] = c[10]
                    r.append(e)
                elif l[0] == ">": e["etapes"] = points(l[1:])
                elif l[0] == "!": e["erreurs"] = points(l[1:])
                elif l[0] == "?": e["securite"] = l[1:].strip()
                elif l[0] == "~": e["respiration"] = l[1:].strip()
                elif l[0] == "-": e["plusFacile"] = liste(l[1:])
                elif l[0] == "+": e["plusDifficile"] = liste(l[1:])
                else: raise ValueError("ligne inconnue")
            except Exception as x: sys.exit(f"{f.name}:{n} : {x!r}\n{l}")
    par = {e["id"]: e for e in r}
    # Relations réciproques : si A est plus facile que B, B est plus difficile que A.
    for e in r:
        for a, b in (("plusFacile", "plusDifficile"), ("plusDifficile", "plusFacile")):
            for i in list(e[a]):
                if i not in par: sys.exit(f"{e['id']} : référence inconnue {i}")
                if e["id"] not in par[i][b] and len(par[i][b]) < 5: par[i][b].append(e["id"])
    # Équivalents : même schéma, muscle principal commun, matériel différent de préférence.
    for e in r:
        proches = []
        for x in r:
            if x is e or x["schema"] != e["schema"] or x["id"] in e["plusFacile"] + e["plusDifficile"]: continue
            commun = len(set(x["muscles"]) & set(e["muscles"]))
            if x["muscles"][0] != e["muscles"][0] and commun < 2: continue
            n = commun * 2 - abs(x["niveau"] - e["niveau"]) + (x["unilateral"] == e["unilateral"]) * 0.5 + (x["mesure"] == e["mesure"]) + (x["materiel"] != e["materiel"]) * 0.5
            proches.append((-n, x["id"]))
        e["equivalents"] = [i for _, i in sorted(proches)[:4]]
    return r

def ecrire(nom, o): (SORTIE / nom).write_text(json.dumps(o, ensure_ascii=False, separators=(",", ":"), sort_keys=True) + "\n")

if __name__ == "__main__":
    m, x = materiel(), exercices()
    ecrire("materiel.json", m); ecrire("exercices.json", x)
    print(len(m), "équipements,", len(x), "exercices")
    if (ICI / "programmes.py").exists():
        sys.path.insert(0, str(ICI))
        import programmes
        p = programmes.construire(x); ecrire("programmes.json", p); print(len(p), "programmes")
        s = programmes.routines(x); ecrire("routines.json", s); print(len(s), "routines")
