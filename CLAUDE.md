# KazFit : consignes pour les agents

App iPhone personnelle de sport, en français, hors ligne, sans serveur ni télémétrie. Lire `docs/PLAN.md` (état réel) et `docs/DECISIONS.md` avant de reprendre.

## Commandes
- Moteur sous Linux (Docker) : `Tools/swift.sh test`. Sur macOS : `swift test --package-path Packages/KazFitCore`
- Données : modifier `Tools/contenu/*.txt`, puis `python3 Tools/contenu/construire.py` et `python3 Tools/validate_data.py`. Ne jamais modifier les JSON à la main.
- Projet Xcode (non versionné) : `xcodegen generate`
- Vérifier la syntaxe SwiftUI sous Linux : `Tools/syntaxe.sh`. La compilation réelle se fait sur GitHub Actions.
- Suivre la CI : `python3 Tools/ci/suivi.py` (état, erreurs, extraction des captures du journal)
- Publier : mettre à jour `MARKETING_VERSION` (`project.yml`) et `CHANGELOG.md`, puis pousser un tag `vX.Y.Z`.

## Contraintes
- Bundle ID `fr.jeho974.kazfit` : ne jamais le changer. iPhone seul, portrait, iOS 26 minimum.
- L'app est signée par un tiers : elle doit rester entièrement utilisable **sans aucun entitlement**. HealthKit, App Group, Live Activity, Bluetooth, GPS et notifications sont tous facultatifs à l'exécution. Jamais de `!` sur l'URL de l'App Group.
- Interdits : iCloud, push distant, WeatherKit, Sign in with Apple, achats intégrés, domaines associés, dépendance tierce, commande d'une machine en Bluetooth.
- Deux éditions, même code : `KazFit` et `KazFitLite` (`#if LITE`). Tout import de HealthKit est sous `#if !LITE`.
- Une base illisible n'est jamais écrasée. Toute évolution de schéma SwiftData crée une nouvelle version et une étape de migration testée.
- Les minuteurs se calculent à partir de dates, jamais d'un compteur décrémenté.
- Dépôt public : aucun secret, e-mail, trace GPS réelle ni donnée de santé. Traces de test synthétiques, en plein océan.
- Pas d'image d'exercice d'origine tierce (droits non établis).

## Conventions
- Logique pure dans `Packages/KazFitCore`, testée sous Linux. Écrans dans `App/Sources/<fonction>`. Composants dans `DesignSystem`.
- Code et identifiants métier en français, textes d'interface en français, vouvoiement neutre.
- Barres de navigation et d'onglets natives. Pas de `.clipped()` sur un conteneur défilant.
- Aucune information transmise par la couleur seule. Cibles tactiles d'au moins 44 pt.
- Ne jamais écrire qu'une fonction marche sans l'avoir exécutée : distinguer « testé en CI », « simulateur » et « à vérifier sur iPhone ».
