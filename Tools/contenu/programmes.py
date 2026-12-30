"""Programmes et routines fournis avec l'app. Écrits pour KazFit, sans source tierce."""
import re, uuid
NS = uuid.UUID("6b617a66-6974-4000-8000-000000000000")
_n = [0]
def uid():
    _n[0] += 1
    return str(uuid.uuid5(NS, str(_n[0]))).upper()

def presc(t):
    """« squat 4x6-10 r120 rpe8 » ou « planche 3x30s r45 » ou « farmer_walk 3x30m r60 »."""
    m = re.fullmatch(r"(\w+) (\d+)x(\d+)(?:-(\d+))?(s|m)? r(\d+)(?: rpe([\d.]+))?(?: \[(\w+)\])?", t.strip())
    if not m: raise SystemExit("prescription illisible : " + t)
    e, s, a, b, u, r, rpe, ty = m.groups()
    c = {}
    if u == "s": c["duree"] = int(a)
    elif u == "m": c["distance"] = float(a)
    else: c["repsMin"], c["repsMax"] = int(a), int(b or a)
    if rpe: c["rpe"] = float(rpe)
    return dict(id=uid(), exerciceID=e, series=int(s), cible=c, repos=int(r), type=ty or "normale", note="")

def J(nom, *blocs, ech=5):
    return dict(nom=nom, genre="musculation", blocs=list(blocs), echauffement=ech)
def R(nom, routine): return dict(nom=nom, genre="mobilite", blocs=[], routine=routine, echauffement=0)
def seg(g, duree=None, distance=None, libelle=None, consigne="", tour=None):
    noms = dict(preparation="Préparation", effort="Effort", recuperation="Récupération", repos="Repos", echauffement="Échauffement", retour="Retour au calme")
    s = dict(genre=g, libelle=libelle or noms[g], consigne=consigne)
    if duree: s["duree"] = float(duree)
    if distance: s["distance"] = float(distance)
    if tour: s["tour"] = tour
    return s
FACILE = "Allure facile : vous devez pouvoir parler."
def course(nom, *segs, activite="course"): return dict(nom=nom, genre="exterieur", blocs=[], activite=activite, plan=dict(nom=nom, segments=list(segs)), echauffement=0)
def footing(m, nom="Footing facile"): return course(f"{nom} {m} min", seg("effort", m * 60, libelle="Footing", consigne=FACILE))
def longue(m): return footing(m, "Sortie longue")
def fractions(n, effort, recup, nom, consigne="Allure soutenue mais régulière.", ech=10, retour=8, metres=False):
    s = [seg("echauffement", ech * 60, consigne="Trot très facile.")]
    for i in range(n):
        s.append(seg("effort", None if metres else effort, effort if metres else None, consigne=consigne, tour=i + 1))
        if i < n - 1: s.append(seg("recuperation", recup, consigne="Trot lent ou marche.", tour=i + 1))
    return course(nom, *s, seg("retour", retour * 60, consigne="Relâchez-vous."))
def tempo(m, ech=10, retour=8):
    return course(f"Tempo {m} min", seg("echauffement", ech * 60, consigne="Trot facile."), seg("effort", m * 60, libelle="Tempo", consigne="Allure confortablement difficile, phrases courtes."), seg("retour", retour * 60, consigne="Trot très lent."))
def cotes(n, s=45):
    return fractions(n, s, 90, f"Côtes {n} × {s} s", "Montez en petites foulées, buste droit.")
def marche_course(tours, marche, courir, nom):
    s = [seg("echauffement", 300, libelle="Marche", consigne="Marche active.")]
    for i in range(tours):
        s += [seg("effort", courir, libelle="Course", consigne=FACILE, tour=i + 1), seg("recuperation", marche, libelle="Marche", consigne="Marche active.", tour=i + 1)]
    return course(nom, *s, seg("retour", 300, libelle="Marche", consigne="Terminez en marchant."))
def hiit(nom, effort, repos, tours, exos, series=1, repos_series=60):
    s = [seg("preparation", 10, consigne=exos[0])]
    for k in range(series):
        for i in range(tours):
            s.append(seg("effort", effort, libelle=exos[i % len(exos)], consigne="Rythme soutenu, technique propre.", tour=i + 1))
            if i < tours - 1: s.append(seg("repos", repos, consigne="Ensuite : " + exos[(i + 1) % len(exos)], tour=i + 1))
        if k < series - 1: s.append(seg("recuperation", repos_series, libelle="Entre les séries", consigne="Respirez, buvez."))
    return dict(nom=nom, genre="intervalles", blocs=[], plan=dict(nom=nom, genre="intervalles", segments=s), echauffement=5)

def copie(j, series=0, decharge=False):
    r = dict(id=uid(), nom=j["nom"], genre=j["genre"], echauffement=j["echauffement"], blocs=[])
    for k in ("routine", "activite"):
        if k in j: r[k] = j[k]
    if "plan" in j: r["plan"] = dict(j["plan"], segments=[dict(s, id=uid()) for s in j["plan"]["segments"]])
    for i, b in enumerate(j["blocs"]):
        ps = [presc(x) for x in ([b] if isinstance(b, str) else b)]
        for p in ps:
            if decharge: p["series"] = max(1, p["series"] - 1)
            elif series and i < 2 and len(ps) == 1: p["series"] = min(6, p["series"] + series)
        r["blocs"].append(dict(id=uid(), prescriptions=ps))
    return r
def cycle(jours, n, decharge=()):
    """Semaines identiques, une série de plus sur les deux premiers exercices à partir de la troisième, décharges indiquées."""
    return [dict(id=uid(), decharge=(w in decharge), jours=[copie(j, 1 if w >= 3 else 0, w in decharge) for j in jours]) for w in range(1, n + 1)]
def semaines(*l, decharge=()): return [dict(id=uid(), decharge=(i + 1 in decharge), jours=[copie(j) for j in s]) for i, s in enumerate(l)]
def P(modele, nom, resume, objectif, niveau, sem, progression="double"):
    return dict(id=str(uuid.uuid5(NS, modele)).upper(), modele=modele, nom=nom, resume=resume, objectif=objectif, niveau=niveau, progression=progression, semaines=sem, modifieLe=0)

def construire(exercices):
    _n[0] = 0
    l = []
    l.append(P("fullbody_debutant", "Premiers pas en salle", "Trois séances complètes par semaine, surtout sur machines, pour apprendre les gestes.", "forme", 1, cycle([
        J("Corps entier A", "presse_horizontale_ex 3x10-15 r90", "presse_poitrine_ex 3x10-15 r90", "tirage_vertical_large 3x10-15 r90", "leg_curl_assis_ex 2x12-15 r60", "planche 3x20s r45"),
        J("Corps entier B", "squat_gobelet 3x10-12 r90", "tirage_horizontal_ex 3x10-15 r90", "dev_epaules_halteres 3x10-12 r90", "pont_fessier 3x12-15 r60", "dead_bug 3x8-10 r45"),
        J("Corps entier C", "presse_45_ex 3x10-15 r90", "dev_incline_halteres 3x10-12 r90", "rowing_appui_ex 3x10-15 r90", "elevations_laterales 2x12-15 r60", "crunch 3x12-15 r45")], 8, (5,))))
    l.append(P("fullbody_intermediaire", "Corps entier, trois jours", "Les grands mouvements à la barre, avec des accessoires choisis.", "muscle", 2, cycle([
        J("Squat et poussée", "squat_barre 3x6-10 r150", "dev_couche_barre 3x6-10 r150", "rowing_barre 3x8-12 r120", ("elevations_laterales 3x12-15 r60", "curl_ez 3x10-12 r60"), "planche 3x45s r45", ech=7),
        J("Charnière et tirage", "souleve_roumain_barre 3x8-10 r150", "tractions 3x5-10 r120", "dev_militaire 3x6-10 r120", ("fente_halteres 2x10-12 r75", "face_pull 3x12-15 r60"), "releve_genoux_suspendu 3x8-12 r60", ech=7),
        J("Volume", "presse_45_ex 3x10-15 r120", "dev_incline_halteres 3x8-12 r90", "tirage_horizontal_ex 3x10-12 r90", ("extension_poulie_corde 3x12-15 r60", "curl_marteau 3x10-12 r60"), "mollets_debout_machine_ex 3x10-15 r60", ech=6)], 9, (5, 9))))
    l.append(P("haut_bas", "Haut et bas, quatre jours", "Deux séances de haut et deux de bas par semaine, une lourde et une en volume.", "muscle", 2, cycle([
        J("Haut lourd", "dev_couche_barre 3x5-8 r150", "rowing_barre 3x6-8 r150", "dev_militaire 3x6-10 r120", "tirage_vertical_serre 3x8-12 r90", ("curl_ez 3x8-12 r60", "barre_au_front 3x8-12 r60"), ech=6),
        J("Bas lourd", "squat_barre 3x5-8 r180", "souleve_roumain_barre 3x6-10 r150", "leg_extension_ex 3x10-15 r75", "mollets_debout_machine_ex 4x8-12 r60", "crunch_poulie 3x10-15 r60", ech=7),
        J("Haut volume", "dev_incline_halteres 3x8-12 r90", "tirage_horizontal_ex 3x10-12 r90", ("ecarte_poulie 3x12-15 r60", "oiseau_poulie 3x12-15 r60"), "elevations_laterales_poulie 3x12-15 r60", ("curl_incline 3x10-12 r60", "extension_nuque_poulie 3x10-12 r60"), ech=5),
        J("Bas volume", "hack_squat_ex 3x8-12 r120", "hip_thrust_barre 3x8-12 r120", "leg_curl_allonge_ex 3x10-15 r75", "fente_marchee 2x12-16 r75", "mollets_assis_machine_ex 4x12-20 r45", ech=6)], 8, (4, 8))))
    l.append(P("ppl_trois", "Poussée, tirage, jambes", "Un découpage simple sur trois jours.", "muscle", 2, cycle([
        J("Poussée", "dev_couche_halteres 4x8-12 r120", "dev_epaules_assis_halteres 3x8-12 r90", "ecarte_poulie 3x12-15 r60", "elevations_laterales 3x12-20 r60", "extension_poulie_corde 3x10-15 r60"),
        J("Tirage", "tirage_vertical_large 4x8-12 r120", "rowing_haltere 3x8-12 r75", "face_pull 3x12-20 r60", "curl_halteres 3x10-12 r60", "curl_marteau 2x10-15 r60"),
        J("Jambes", "squat_barre 4x6-10 r150", "souleve_roumain_halteres 3x8-12 r120", "leg_curl_assis_ex 3x10-15 r75", "leg_extension_ex 3x12-15 r60", "mollets_debout_machine_ex 4x10-15 r60", ech=7)], 8, (5,))))
    l.append(P("ppl_six", "Poussée, tirage, jambes, six jours", "Volume élevé pour pratiquants confirmés qui récupèrent bien.", "muscle", 3, cycle([
        J("Poussée A", "dev_couche_barre 4x5-8 r150", "dev_epaules_halteres 3x8-10 r90", "dips_paralleles 3x8-12 r90", "elevations_laterales_poulie 4x12-15 r45", "extension_nuque_poulie 3x10-12 r60"),
        J("Tirage A", "tractions 4x6-10 r120", "rowing_barre 3x6-10 r120", "tirage_horizontal_large 3x10-12 r75", "oiseau_poulie 3x12-15 r45", "curl_ez 3x8-12 r60"),
        J("Jambes A", "squat_barre 4x5-8 r180", "souleve_roumain_barre 3x8-10 r120", "leg_extension_ex 3x12-15 r60", "leg_curl_assis_ex 3x10-15 r60", "mollets_debout_machine_ex 4x8-12 r60", ech=7),
        J("Poussée B", "dev_incline_barre 4x6-10 r120", "presse_poitrine_ex 3x10-12 r90", "dev_arnold 3x10-12 r75", "ecarte_poulie_basse 3x12-15 r45", "extension_poulie_corde 3x12-15 r45"),
        J("Tirage B", "rowing_t_bar 4x8-10 r120", "tirage_vertical_unilateral 3x10-12 r60", "pull_over_poulie 3x12-15 r60", "face_pull 3x15-20 r45", "curl_incline 3x10-12 r60"),
        J("Jambes B", "souleve_de_terre 3x3-5 r180", "squat_bulgare_halteres 3x8-12 r90", "hip_thrust_barre 3x8-12 r90", "leg_curl_allonge_ex 3x10-12 r60", "mollets_assis_machine_ex 4x12-20 r45", ech=8)], 6, (6,))))
    l.append(P("force_base", "Force, les bases", "Peu d’exercices, progression linéaire prudente à la barre.", "force", 2, cycle([
        J("Force A", "squat_barre 3x5 r180", "dev_couche_barre 3x5 r180", "rowing_barre 3x6-8 r120", "planche 3x40s r60", ech=8),
        J("Force B", "souleve_de_terre 2x5 r180", "dev_militaire 3x5 r180", "tractions 3x5-8 r120", "pallof_poulie 3x10-12 r45", ech=8),
        J("Force C", "squat_barre 3x5 r180", "dev_couche_barre 3x5 r180", "tirage_horizontal_ex 3x8-10 r90", "farmer_walk 3x30m r90", ech=8)], 8, (4, 8)), "lineaire"))
    l.append(P("force_rpe", "Force avancée au ressenti", "Quatre séances pilotées par l’effort ressenti, pour pratiquants confirmés.", "force", 3, cycle([
        J("Squat", "squat_barre 4x3-5 r210 rpe8", "squat_pause 3x4-6 r150 rpe7", "leg_curl_assis_ex 3x8-12 r75", "planche_lestee 3x40s r60", ech=10),
        J("Développé couché", "dev_couche_barre 4x3-5 r210 rpe8", "dev_couche_pause 3x4-6 r150 rpe7", "rowing_banc_incline 4x8-10 r90", "extension_poulie_barre 3x10-12 r60", ech=8),
        J("Soulevé de terre", "souleve_de_terre 3x2-4 r240 rpe8", "souleve_roumain_barre 3x6-8 r150 rpe7", "tractions_lestees 3x5-8 r120", "roue_abdos_ex 3x8-12 r60", ech=10),
        J("Développé militaire", "dev_militaire 4x4-6 r180 rpe8", "dev_couche_prise_serree 3x6-8 r120 rpe7", "tirage_horizontal_ex 4x8-12 r90", "face_pull 3x12-15 r60", ech=8)], 8, (4, 8)), "rpe"))
    l.append(P("hypertrophie", "Volume musculaire, cinq jours", "Chaque muscle travaillé deux fois par semaine, en salle.", "muscle", 3, cycle([
        J("Pectoraux et dos", "dev_incline_halteres 4x8-12 r90", "rowing_appui_ex 4x8-12 r90", ("pec_deck_ex 3x12-15 r60", "pull_over_poulie 3x12-15 r60"), "dips_paralleles 3x8-12 r90"),
        J("Jambes, quadriceps", "hack_squat_ex 4x8-12 r120", "presse_45_ex 3x12-15 r120", "leg_extension_ex 3x12-20 r60", "leg_curl_assis_ex 3x10-15 r60", "mollets_debout_machine_ex 4x10-15 r45"),
        J("Épaules et bras", "presse_epaules_ex 4x8-12 r90", "elevations_laterales_poulie 4x12-20 r45", ("curl_incline 3x8-12 r60", "extension_nuque_poulie 3x10-15 r60"), ("curl_marteau 3x10-12 r60", "extension_poulie_corde 3x12-15 r60")),
        J("Dos et pectoraux", "tirage_vertical_large 4x8-12 r90", "dev_couche_halteres 4x8-12 r90", "tirage_horizontal_large 3x10-15 r75", "ecarte_poulie 3x12-15 r60", "oiseau_machine_ex 3x12-20 r45"),
        J("Jambes, arrière", "souleve_roumain_barre 4x8-10 r120", "hip_thrust_machine_ex 3x8-12 r90", "leg_curl_allonge_ex 3x10-15 r60", "squat_bulgare_halteres 3x10-12 r75", "mollets_assis_machine_ex 4x12-20 r45")], 8, (5,))))
    l.append(P("machines", "Tout sur machines", "Des séances guidées par les machines, faciles à suivre dans une salle inconnue.", "forme", 1, cycle([
        J("Machines A", "presse_horizontale_ex 3x12-15 r75", "presse_poitrine_ex 3x12-15 r75", "rowing_appui_ex 3x12-15 r75", "presse_epaules_ex 2x12-15 r75", "crunch_machine_ex 3x12-15 r45"),
        J("Machines B", "leg_extension_ex 3x12-15 r60", "leg_curl_assis_ex 3x12-15 r60", "tirage_vertical_large 3x12-15 r75", "pec_deck_ex 3x12-15 r60", "mollets_presse_ex 3x12-20 r45")], 8, (6,))))
    l.append(P("maison_debutant", "Maison sans matériel, débutant", "Trois séances au poids du corps, dans deux mètres carrés.", "forme", 1, cycle([
        J("Maison A", "squat 3x10-15 r60", "pompes_genoux 3x6-12 r75", "tirage_ventral_y 3x10-12 r60", "pont_fessier 3x12-15 r45", "planche 3x20s r45"),
        J("Maison B", "fente_arriere 3x8-10 r60", "pompes_pike 3x5-8 r75", "superman 3x10-12 r45", "abduction_couchee 2x12-15 r30", "dead_bug 3x8-10 r45"),
        J("Maison C", "squat 3x12-20 r60", "pompes_genoux 3x8-12 r75", "good_morning_vide 3x12-15 r45", "mollets_debout 3x15-20 r45", "planche_laterale 2x20s r45")], 6, (4,))))
    l.append(P("maison_intermediaire", "Maison sans matériel, intermédiaire", "Quatre séances plus exigeantes, toujours sans rien acheter.", "muscle", 2, cycle([
        J("Poussée maison", "pompes 4x8-15 r75", "pompes_pike 3x6-12 r75", "pompes_diamant 3x6-12 r60", "planche_epaules 3x10-16 r45"),
        J("Jambes maison", "fente_marchee 3x12-16 r75", "souleve_roumain_une_jambe 3x8-12 r60", "squat_saute 3x8-12 r75", "pont_fessier_une_jambe 3x10-15 r45", "mollets_debout 3x20-25 r30"),
        J("Dos et tronc", "tirage_ventral_y 4x10-15 r45", "superman 3x12-15 r45", "hollow_hold 3x25s r45", "planche_laterale 3x30s r30", "bird_dog 3x8-10 r30"),
        J("Circuit complet", ("squat 4x15 r60", "pompes 4x10 r60", "fente_arriere 4x10 r60", "mountain_climber 4x30s r60"), "crunch_inverse 3x12-15 r45")], 6, (4,))))
    l.append(P("halteres", "Haltères seuls", "Quatre séances haut et bas avec une paire d’haltères, sans banc.", "muscle", 2, cycle([
        J("Haut A", "floor_press_halteres 4x8-12 r90", "rowing_halteres_penche 4x8-12 r90", "dev_epaules_halteres 3x8-12 r75", ("curl_halteres 3x10-12 r60", "extension_halteres_allonge 3x10-12 r60")),
        J("Bas A", "squat_gobelet 4x10-15 r90", "souleve_roumain_halteres 4x8-12 r90", "fente_halteres 3x10-12 r75", "mollets_halteres 3x15-20 r45", "planche 3x40s r45"),
        J("Haut B", "dev_epaules_halteres 4x8-12 r90", "floor_press_halteres 3x10-15 r75", "oiseau_halteres 3x12-15 r60", ("elevations_laterales 3x12-15 r45", "curl_marteau 3x10-12 r45")),
        J("Bas B", "squat_sumo 4x10-15 r90", "hip_thrust_haltere 4x10-15 r75", "souleve_une_jambe_haltere 3x8-10 r75", "russian_twist_leste 3x12-16 r45")], 8, (5,))))
    l.append(P("elastiques", "Élastiques partout", "Trois séances complètes avec des élastiques, idéales en voyage.", "forme", 1, cycle([
        J("Élastiques A", "squat_elastique 3x12-15 r60", "poussee_elastique_debout 3x12-15 r60", "rowing_elastique 3x12-15 r60", "elevations_laterales_elastique 3x12-15 r45", "pallof_elastique 3x10-12 r45"),
        J("Élastiques B", "souleve_elastique 3x12-15 r60", "tirage_vertical_elastique 3x12-15 r60", "dev_elastique 3x10-15 r60", "curl_elastique 3x12-15 r45", "extension_triceps_elastique 3x12-15 r45"),
        J("Élastiques C", "fente_arriere 3x10-12 r60", "pompes 3x6-12 r60", "face_pull_elastique 3x15-20 r45", "leg_curl_elastique 3x12-15 r45", "bucheron_elastique 3x10-12 r45")], 6, (4,))))
    l.append(P("kettlebell", "Kettlebell", "Force et souffle avec une ou deux kettlebells.", "forme", 2, cycle([
        J("Balancier", "swing_kettlebell 5x12-15 r60", "squat_gobelet 4x8-12 r75", "rowing_kettlebell 3x8-12 r60", "valise_walk 3x30m r45", ech=7),
        J("Poussée et gainage", "dev_kettlebell 4x5-8 r90", "floor_press_kettlebell 3x8-12 r60", "souleve_roumain_halteres 3x10-12 r75", "planche_laterale 3x30s r30", ech=7),
        J("Complexe", ("clean_kettlebell 4x6-8 r90", "squat_gobelet 4x8 r90", "swing_kettlebell 4x15 r90"), "porte_gobelet 3x40m r60", "russian_twist_leste 3x12-16 r45", ech=7)], 8, (4, 8))))
    l.append(P("calisthenie", "Calisthénie", "Tractions, dips et gainage pour maîtriser son corps.", "force", 2, cycle([
        J("Tirer", "tractions 5x3-8 r120", "rowing_inverse 4x8-12 r90", "tractions_negatives 3x3-5 r90", "releve_genoux_suspendu 3x8-15 r60", ech=8),
        J("Pousser", "dips_paralleles 5x4-10 r120", "pompes_pike 4x6-10 r90", "pompes_diamant 3x8-15 r75", "planche_epaules 3x12-16 r45", ech=8),
        J("Jambes", "squat_pistolet_assiste 4x5-8 r90", "squat_cosaque 3x8-10 r60", "pont_fessier_une_jambe 3x12-15 r45", "mollets_marche 4x12-20 r45", ech=6),
        J("Mélange", "tractions_supination 4x4-8 r120", "pompes_declinees 4x8-15 r75", "hollow_hold 4x25s r45", "suspension_active 3x30s r60", ech=8)], 8, (4, 8))))
    l.append(P("tronc", "Tronc solide", "Trois séances courtes pour les abdominaux, les obliques et le bas du dos.", "forme", 1, cycle([
        J("Stabilité", "planche 3x30s r30", "dead_bug 3x8-12 r30", "bird_dog 3x8-10 r30", "planche_laterale 2x25s r30", ech=3),
        J("Rotation", "crunch_velo 3x12-20 r30", "russian_twist 3x12-20 r30", "planche_ours 3x20s r30", "superman 3x10-15 r30", ech=3),
        J("Flexion", "crunch_inverse 3x10-15 r30", "crunch 3x12-20 r30", "mountain_climber 3x30s r30", "pont_fessier 3x12-15 r30", ech=3)], 6, (4,))))
    l.append(P("mobilite", "Mobilité chaque jour", "Cinq routines courtes par semaine pour bouger plus librement.", "mobilite", 1, semaines(*[[R("Hanches", "hanches"), R("Haut du dos et épaules", "epaules"), R("Yoga doux", "yoga_doux"), R("Chevilles et mollets", "chevilles"), R("Dos", "dos")]] * 4)))
    l.append(P("remise_en_forme", "Remise en forme", "Marche, renforcement doux et mobilité pour reprendre après une pause.", "forme", 1, semaines(*[[
        course(f"Marche active {m} min", seg("effort", m * 60, libelle="Marche", consigne="Marche rapide, vous pouvez parler."), activite="marche"),
        J("Renforcement doux", "squat_chaise 3x8-12 r60", "pompes_inclinees 3x8-12 r60", "good_morning_vide 2x10-12 r45", "pont_fessier 3x10-15 r45", "planche_genoux 3x20s r45"),
        R("Dos et hanches", "dos")] for m in (20, 25, 30, 30, 35, 40)])))
    l.append(P("express_10", "Express 10 minutes", "Cinq séances très courtes, pour ne pas perdre le rythme.", "forme", 1, cycle([
        J("Jambes express", ("squat 3x12-15 r30", "fente_arriere 3x8-10 r30"), "mollets_debout 2x15-20 r20", ech=1),
        J("Haut express", ("pompes 3x6-12 r30", "tirage_ventral_y 3x10-12 r30"), "planche 2x25s r20", ech=1),
        hiit("Souffle express", 30, 30, 8, ["Jumping jack", "Montées de genoux", "Talons-fesses", "Boxe dans le vide"]),
        J("Tronc express", ("dead_bug 3x8-10 r30", "crunch_velo 3x12-16 r30"), "superman 2x10-12 r20", ech=1),
        R("Récupération express", "reveil")], 4)))
    l.append(P("express_20", "Express 20 minutes", "Trois circuits efficaces avec des haltères.", "forme", 2, cycle([
        J("Circuit A", ("squat_gobelet 3x10-12 r75", "floor_press_halteres 3x10-12 r75", "rowing_halteres_penche 3x10-12 r75"), "planche 2x30s r30", ech=3),
        J("Circuit B", ("souleve_roumain_halteres 3x10-12 r75", "dev_epaules_halteres 3x8-12 r75", "fente_halteres 3x8-10 r75"), "crunch_inverse 2x12-15 r30", ech=3),
        J("Circuit C", ("thruster_halteres 4x8-10 r75", "oiseau_halteres 4x12-15 r75"), "russian_twist_leste 3x12-16 r30", ech=3)], 6, (4,))))
    circuit = ["Squat", "Pompes", "Grimpeur", "Fentes", "Planche", "Jumping jack"]
    l.append(P("hiit_maison", "HIIT à la maison", "Trois séances par intervalles sans matériel, de 20 à 30 minutes.", "endurance", 2, semaines(*[[
        hiit("Intervalles 30/30", 30, 30, 12 + 2 * (k // 2), circuit),
        hiit("Pyramide de souffle", 40, 20, 6, ["Montées de genoux", "Squat sauté", "Burpee sans saut"], 2 + (k > 2), 90),
        hiit("Tabata double", 20, 10, 8, ["Grimpeur", "Squat"], 2, 90)] for k in range(6)], decharge=())))
    l.append(P("jambes_fessiers", "Jambes et fessiers", "Trois séances centrées sur le bas du corps, avec un rappel du haut.", "muscle", 2, cycle([
        J("Fessiers", "hip_thrust_barre 4x8-12 r120", "squat_bulgare_halteres 3x8-12 r90", "kickback_poulie 3x12-15 r45", "abducteurs_machine_ex 3x15-20 r45", ech=6),
        J("Quadriceps et haut", "squat_barre 4x6-10 r150", "tirage_vertical_large 3x10-12 r75", "presse_poitrine_ex 3x10-12 r75", "leg_extension_ex 3x12-15 r60", ech=7),
        J("Arrière des cuisses", "souleve_roumain_barre 4x8-10 r120", "leg_curl_assis_ex 3x10-15 r60", "extension_lombaire_banc 3x10-15 r60", "adducteurs_machine_ex 3x12-15 r45", "mollets_assis_machine_ex 3x12-20 r45", ech=6)], 8, (5,))))
    l.append(P("posture", "Dos et posture", "Tirages, arrière d’épaule et mobilité pour ceux qui restent assis.", "forme", 1, cycle([
        J("Tirages", "tirage_horizontal_ex 3x10-15 r75", "face_pull 3x12-20 r60", "tirage_vertical_serre 3x10-15 r75", "bird_dog 3x8-10 r30"),
        R("Haut du dos", "epaules"),
        J("Arrière d’épaule et hanches", "rowing_haltere 3x10-12 r60", "oiseau_machine_ex 3x12-20 r60", "pont_fessier 3x12-15 r45", "planche_laterale 2x25s r30")], 6, (4,))))
    # Course
    l.append(P("reprise_course", "Reprise de la course", "De la marche à 30 minutes de course continue, en huit semaines.", "endurance", 1, semaines(*[
        [marche_course(t, m, c, f"Marche et course {i}") for i in (1, 2, 3)] if c else [footing(d, "Course continue") for d in ds]
        for t, m, c, ds in [(8, 90, 60, 0), (7, 90, 90, 0), (6, 90, 120, 0), (5, 90, 180, 0), (4, 90, 300, 0), (3, 90, 480, 0), (2, 60, 720, 0), (0, 0, 0, (22, 25, 30))]])))
    l.append(P("cinq_km", "Objectif 5 km", "Trois sorties par semaine pour courir 5 km plus à l’aise.", "endurance", 1, semaines(
        [footing(25), fractions(6, 60, 90, "Fractionné 6 × 1 min"), longue(30)], [footing(25), fractions(8, 60, 90, "Fractionné 8 × 1 min"), longue(35)],
        [footing(30), cotes(6), longue(40)], [footing(25), fractions(5, 60, 90, "Rappel 5 × 1 min"), longue(30)],
        [footing(30), fractions(5, 180, 120, "Fractionné 5 × 3 min"), longue(45)], [footing(30), tempo(15), longue(45)],
        [footing(30), fractions(4, 800, 150, "Fractionné 4 × 800 m", metres=True), longue(40)],
        [footing(20), fractions(4, 60, 90, "Réveil 4 × 1 min"), course("5 km", seg("echauffement", 600, consigne="Trot facile."), seg("effort", None, 5000, "5 km", "Partez prudemment, accélérez à la fin."), seg("retour", 300, consigne="Marchez."))], decharge=(4, 8))))
    l.append(P("dix_km", "Objectif 10 km", "Trois à quatre sorties par semaine, avec seuil et côtes.", "endurance", 2, semaines(
        [footing(35), fractions(8, 60, 60, "Fractionné 8 × 1 min"), longue(50)], [footing(35), tempo(15), longue(55)], [footing(40), cotes(8), footing(30), longue(60)],
        [footing(30), fractions(6, 60, 60, "Rappel 6 × 1 min"), longue(45)], [footing(40), fractions(5, 1000, 120, "Fractionné 5 × 1 km", metres=True), footing(30), longue(65)],
        [footing(40), tempo(20), footing(30), longue(70)], [footing(40), fractions(6, 1000, 120, "Fractionné 6 × 1 km", metres=True), footing(35), longue(75)],
        [footing(35), tempo(15), longue(55)], [footing(40), tempo(25), footing(30), longue(65)],
        [footing(30), fractions(4, 60, 90, "Réveil 4 × 1 min"), course("10 km", seg("echauffement", 600, consigne="Trot facile."), seg("effort", None, 10000, "10 km", "Allure régulière, gardez de la marge jusqu’au 7e kilomètre."), seg("retour", 300, consigne="Marchez."))], decharge=(4, 8, 10))))
    l.append(P("semi", "Objectif semi-marathon", "Douze semaines pour courir 21,1 km, avec des sorties longues progressives.", "endurance", 2, semaines(
        [footing(40), tempo(15), longue(65)], [footing(40), cotes(8), footing(30), longue(75)], [footing(45), tempo(20), footing(30), longue(85)], [footing(35), fractions(6, 60, 60, "Rappel 6 × 1 min"), longue(65)],
        [footing(45), fractions(5, 1000, 120, "Fractionné 5 × 1 km", metres=True), footing(35), longue(90)], [footing(45), tempo(25), footing(35), longue(100)],
        [footing(50), fractions(4, 2000, 150, "Fractionné 4 × 2 km", metres=True), footing(35), longue(110)], [footing(40), tempo(15), longue(80)],
        [footing(50), tempo(30), footing(40), longue(115)], [footing(45), fractions(3, 3000, 180, "Fractionné 3 × 3 km", metres=True), footing(35), longue(100)],
        [footing(40), tempo(20), longue(70)],
        [footing(30), fractions(4, 60, 90, "Réveil 4 × 1 min"), course("Semi-marathon", seg("echauffement", 480, consigne="Trot très facile."), seg("effort", None, 21097.5, "Semi-marathon", "Partez plus lentement que prévu et buvez régulièrement."), seg("retour", 300, consigne="Marchez."))], decharge=(4, 8, 11, 12))))
    return l

def routines(exercices):
    U = {e["id"]: e["unilateral"] for e in exercices}
    def r(i, nom, genre, resume, etapes, muscles=""):
        l = []
        for t in etapes.split(","):
            e, d = t.split()
            l.append(dict(exerciceID=e, duree=int(d), deuxCotes=U[e]))
        return dict(id=i, nom=nom, genre=genre, resume=resume, etapes=l, groupes=muscles.split())
    return [
        r("ech_general", "Échauffement général", "echauffement", "Réveille tout le corps avant une séance.", "jumping_jack 40,circulation_bras 30,cercles_hanches 30,chat_vache 40,squat 40,good_morning_vide 40", "tronc"),
        r("ech_haut", "Échauffement haut du corps", "echauffement", "Épaules, omoplates et poignets avant une poussée ou un tirage.", "circulation_bras 40,cercles_epaules 40,ange_mur 40,rotation_thoracique 30,tirage_ventral_y 40,pompes_inclinees 30", "pectoraux dos epaules bras"),
        r("ech_bas", "Échauffement bas du corps", "echauffement", "Hanches, genoux et chevilles avant les squats et les charnières.", "balancement_jambes 30,cercles_hanches 30,mobilite_cheville 30,pont_fessier 40,good_morning_vide 40,squat 40", "cuisses fessiers mollets"),
        r("ech_course", "Échauffement course", "echauffement", "Avant une sortie, surtout si elle est rapide.", "cercles_chevilles 20,balancement_jambes 30,montees_genoux 30,talons_fesses 30,mollets_debout 30,fente_marchee 40"),
        r("hanches", "Hanches", "ciblee", "Ouvre les hanches raidies par la position assise.", "cercles_hanches 40,etirement_flechisseurs 45,etirement_fessier 45,papillon 60,grenouille 45,meilleur_etirement 40,squat_profond_tenu 40"),
        r("dos", "Dos", "ciblee", "Mobilise la colonne en douceur.", "respiration_ventrale 60,chat_vache 60,bird_dog 40,rotation_thoracique 40,cobra 30,enfant 60,torsion_couchee 45"),
        r("epaules", "Épaules et haut du dos", "ciblee", "Redresse le haut du dos et libère les épaules.", "cercles_epaules 40,ange_mur 60,livre_ouvert 45,etirement_pectoraux 40,etirement_epaule 30,etirement_dorsal 45,etirement_cou 30"),
        r("chevilles", "Chevilles et mollets", "ciblee", "Utile pour le squat et la course.", "cercles_chevilles 30,mobilite_cheville 45,etirement_mollet 45,tibial_mur 40,mollets_debout 40,arbre 40"),
        r("etirement_jambes", "Étirements des jambes", "etirement", "À faire à distance d’un effort intense.", "etirement_quadriceps 40,etirement_ischios 45,etirement_flechisseurs 45,etirement_mollet 40,papillon 60,etirement_fessier 45"),
        r("etirement_haut", "Étirements du haut du corps", "etirement", "Poitrine, dos, bras et cou.", "etirement_pectoraux 40,etirement_dorsal 45,etirement_triceps 30,etirement_epaule 30,etirement_cou 30,livre_ouvert 40"),
        r("etirement_complet", "Étirements complets", "etirement", "Un tour complet, lent et confortable.", "enfant 60,chat_vache 45,etirement_dorsal 40,etirement_pectoraux 40,etirement_flechisseurs 45,etirement_ischios 45,etirement_fessier 45,etirement_mollet 40,torsion_couchee 45"),
        r("yoga_doux", "Yoga doux", "yoga", "Un enchaînement lent, accessible à tous.", "respiration_ventrale 60,chat_vache 60,chien_tete_en_bas 40,guerrier_1 30,guerrier_2 30,triangle 30,arbre 30,enfant 60,torsion_couchee 45"),
        r("yoga_tonique", "Yoga tonique", "yoga", "Des postures debout tenues plus longtemps.", "chat_vache 40,chien_tete_en_bas 45,planche 30,cobra 30,chien_tete_en_bas 45,guerrier_1 45,guerrier_2 45,triangle 40,pigeon 45,pont_yoga 45,enfant 60"),
        r("pilates_base", "Pilates de base", "pilates", "Tronc et contrôle, au sol.", "respiration_ventrale 45,enroulement_debout 45,dead_bug 45,pilates_roll_up 45,pilates_cent 60,clamshell 40,pont_fessier 45,bird_dog 40,enfant 45"),
        r("pilates_tronc", "Pilates centre fort", "pilates", "Un cran plus difficile, centré sur les abdominaux.", "pilates_cent 60,pilates_roll_up 45,crunch_velo 40,planche_laterale 25,hollow_hold 25,superman 40,abduction_couchee 40,enfant 45"),
        r("retour_calme", "Retour au calme", "retour", "Fait redescendre le rythme après l’effort.", "respiration_ventrale 60,etirement_quadriceps 30,etirement_ischios 30,etirement_pectoraux 30,enfant 60,jambes_au_mur 90"),
        r("retour_course", "Retour au calme après course", "retour", "Mollets, cuisses et hanches après une sortie.", "etirement_mollet 40,etirement_quadriceps 40,etirement_ischios 40,etirement_flechisseurs 40,etirement_fessier 40,jambes_au_mur 90"),
        r("reveil", "Réveil en douceur", "ciblee", "Six minutes pour commencer la journée.", "respiration_ventrale 45,chat_vache 45,cercles_epaules 30,cercles_hanches 30,enroulement_debout 40,etirement_flechisseurs 30,squat 30"),
        r("bureau", "Pause au bureau", "ciblee", "Sans s’allonger, en tenue de ville.", "etirement_cou 25,cercles_epaules 30,etirement_pectoraux 30,etirement_dorsal 40,squat_chaise 40,etirement_mollet 30"),
        r("rouleau", "Auto-massage au rouleau", "retour", "Demande un rouleau et une balle.", "mollets_rouleau 45,cuisses_rouleau 45,dos_rouleau 60,balle_fessier 45,balle_pied 45"),
        r("respiration", "Respiration calme", "respiration", "Cinq minutes pour se relâcher.", "respiration_ventrale 120,respiration_carree 180"),
        r("sommeil", "Avant de dormir", "respiration", "Relâchement lent, lumière basse.", "enfant 60,torsion_couchee 45,etirement_fessier 40,jambes_au_mur 120,respiration_ventrale 120"),
    ]
