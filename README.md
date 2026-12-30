# KazFit

Application iPhone personnelle de sport : musculation, course, cardio, HIIT et mobilité. En français, hors ligne, sans compte, sans publicité, sans serveur.

- 373 exercices avec carte musculaire, 27 programmes, 22 routines de mobilité.
- Séances guidées avec charge proposée, repos automatique, supersets et calcul des disques selon votre inventaire.
- Générateur de séances et de programmes par règles, qui explique ses choix.
- Course, marche, randonnée, trail et vélo au GPS, écran verrouillé. Import et export GPX.
- Machines de cardio, ceintures et tapis Bluetooth en lecture seule.
- Tabata, EMOM, AMRAP, For Time, intervalles, boxe.
- Records, 1RM estimé, volume par muscle, charge d'entraînement.

iPhone sous iOS 26 ou plus récent.

## Aperçu
| Aujourd’hui | Séance et repos | Fiche d’exercice | Volume par muscle |
| :---: | :---: | :---: | :---: |
| <img src="docs/captures/aujourdhui.jpg" width="200" alt="Écran Aujourd’hui : semaine en cours, séance du jour, récupération"> | <img src="docs/captures/seance.jpg" width="200" alt="Séance de musculation avec le repos en cours"> | <img src="docs/captures/exercice.jpg" width="200" alt="Fiche du squat à la barre avec animation et carte musculaire"> | <img src="docs/captures/volume.jpg" width="200" alt="Volume par muscle sur la semaine"> |

| Course | Tabata | Progression | Séance sur mesure |
| :---: | :---: | :---: | :---: |
| <img src="docs/captures/course.jpg" width="200" alt="Course en cours avec allure, dénivelé et tracé"> | <img src="docs/captures/tabata.jpg" width="200" alt="Minuteur Tabata pendant l’effort"> | <img src="docs/captures/progression.jpg" width="200" alt="Courbe du 1RM estimé au squat"> | <img src="docs/captures/generateur.jpg" width="200" alt="Séance sur mesure et sa proposition"> |

Captures faites par la CI sur simulateur, avec des données inventées. Le tracé est en plein océan.

## Installer avec FlareStore
1. Ouvrir la page [Releases](https://github.com/Jeho974/KazFit/releases) et télécharger `KazFit.ipa`.
2. L'importer dans FlareStore, la signer, l'installer.
3. En cas d'échec, faire de même avec `KazFit-Lite.ipa` : même app et mêmes données, sans widget, Live Activity ni Apple Santé.
4. Dans l'app : Aujourd'hui, Réglages, Diagnostic. L'écran indique ce que la signature autorise.

L'empreinte SHA-256 de chaque fichier est publiée avec la version. Pour une mise à jour, installer par-dessus sans supprimer l'app.

## Sauvegarder
Réglages, Sauvegarde et exports, « Exporter une sauvegarde », puis « Enregistrer dans Fichiers ». **À faire avant chaque nouvelle signature** : une réinstallation peut effacer les données. La restauration montre un aperçu, puis fusionne ou remplace. KazFit garde aussi ses huit dernières sauvegardes automatiques dans Fichiers, dossier KazFit.

## Documents
[Limites connues](docs/LIMITATIONS.md), [vie privée](docs/PRIVACY.md), [sources et formules](docs/SOURCES.md), [vérifications sur iPhone](docs/TEST_IPHONE.md), [état du projet](docs/PLAN.md), [décisions](docs/DECISIONS.md).

## Développer
`Tools/swift.sh test` teste le moteur sous Linux avec Docker. Sur macOS : `xcodegen generate`, puis ouvrir `KazFit.xcodeproj`. Voir `CLAUDE.md`.

KazFit ne remplace pas un avis médical. Licence MIT.
