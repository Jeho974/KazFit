#!/usr/bin/env python3
"""Contrôle des données d'exercices."""
import json, pathlib
R = pathlib.Path(__file__).resolve().parent.parent / "Packages/KazFitCore/Sources/KazFitCore/Resources"
print(len(json.load(open(R / "exercices.json"))), "exercices")
