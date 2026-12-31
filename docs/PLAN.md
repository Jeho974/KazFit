# Plan

État réel du projet au 31 décembre 2026. Une case cochée signifie : fait et vérifié par la CI (moteur sous Linux, app sur simulateur). Ce qui dépend d'un vrai iPhone est listé dans [TEST_IPHONE.md](TEST_IPHONE.md).

## Phase 0 : chaîne de livraison
- [x] CI : données, moteur, types, app, parcours, captures
- [x] Deux IPA non signées construites à chaque envoi
- [x] Release `v1.0.0` avec les deux IPA (la version d'essai `v0.0.1` n'a pas été publiée)
- [ ] Signature FlareStore vérifiée sur iPhone (par l'utilisateur)

## Phase 1 : socle
- [x] Modèle de données, base illisible, migration, 1 000 séances
- [x] Sauvegarde, restauration, sauvegardes tournantes
- [x] Design system, clair, sombre et grands textes
- [x] Matériel, lieux, inventaire de charges
- [ ] Rappels : écrits, à vérifier sur iPhone

## Phase 2 : bibliothèque
- [x] 373 exercices, validation, recherche, filtres, fiches, carte musculaire, animations, exercices personnalisés

## Phase 3 : séance de musculation
- [x] Séance, repos, remplacements, disques, échauffement, bilan, reprise après fermeture forcée

## Phase 4 : programmes
- [x] 27 programmes, éditeur, générateur, progression, calendrier

## Phase 5 : course et cardio
- [x] Calculs GPS, séances guidées, GPX, machines, décodage Bluetooth (traces et trames synthétiques)
- [ ] GPS réel, écran verrouillé, météo et capteurs Bluetooth : écrits, à vérifier sur iPhone

## Phase 6 : HIIT, mobilité, statistiques
- [x] Minuteurs, 22 routines, records, volume, charge d'entraînement, suivi du corps
- [ ] Sons et annonces écran verrouillé : à vérifier sur iPhone

## Phase 7 : Live Activity, widget, Siri, Apple Santé
- [x] Compilés dans l'édition complète, absents de l'édition Lite, sans effet quand la signature les refuse
- [ ] Fonctionnement réel : à vérifier sur iPhone, selon la signature

## Phase 8 : audit et `v1.0.0`
- [x] Toutes les captures relues en clair, en sombre et en grands textes
- [x] Release `v1.0.0` publiée le 31 décembre 2026
- [x] Version `1.0.1` publiée le 31 décembre 2026 : app réservée à l'iPhone (la 1.0.0 se déclarait aussi compatible iPad)
