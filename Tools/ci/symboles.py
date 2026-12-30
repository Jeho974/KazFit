#!/usr/bin/env python3
"""Relève les symboles SF utilisés dans le code, pour que les tests vérifient qu'ils existent."""
import glob, os, re
os.chdir(os.path.dirname(os.path.abspath(__file__)) + "/../..")
noms = set()
for f in glob.glob("App/Sources/**/*.swift", recursive=True) + glob.glob("DesignSystem/*.swift") + glob.glob("Extensions/**/*.swift", recursive=True):
    for l in open(f):
        if re.search(r"systemImage|systemName|icone|Image|lien\(|rond\(|bouton\(|ligne\(|systemImageName", l):
            noms |= {m for m in re.findall(r'"([a-z0-9]+(?:\.[a-z0-9]+)*)"', l)}
exclus = {"kazfit", "tapis", "essai", "map"} | {n for n in noms if n.isdigit()}
simples = {"link", "minus", "plus", "timer", "heart", "camera", "calendar", "pencil", "trash", "stopwatch", "checkmark", "xmark", "ellipsis", "circle", "bandage", "flame", "clock", "folder", "trophy", "scissors", "dumbbell", "map", "flag", "wind", "repeat", "stethoscope", "externaldrive", "tablecells", "bell", "faceid", "mappin", "bookmark", "star", "magnifyingglass", "sun", "square"}
noms = sorted(n for n in noms if ("." in n and not n.startswith(("fr.", "com."))) or n in simples)
open("Tests/Symboles.swift", "w").write("// Produit par Tools/ci/symboles.py\nnonisolated let symbolesDuCode: Set<String> = [\n" + "".join(f'    "{n}",\n' for n in noms) + "]\n")
print(len(noms), "symboles")
