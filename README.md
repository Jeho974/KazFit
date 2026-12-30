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
