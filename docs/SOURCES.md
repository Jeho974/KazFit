# Sources et droits

## Contenu
- **Exercices (373), routines (22) et programmes (27)** : textes rédigés pour KazFit, en français. Sources de travail dans `Tools/contenu`.
- **Silhouettes animées et carte musculaire** : dessins originaux, produits par `Tools/dessins`. Une pose jugée douteuse n'est pas affichée : la fiche montre alors le texte et la carte musculaire.
- **Icône et identité** : originales.
- **Symboles** : SF Symbols d'Apple, utilisés dans l'app comme le prévoit leur licence.
- **Carte** : Plans d'Apple (MapKit).
- **Météo**, facultative : [Open-Meteo](https://open-meteo.com), données sous licence CC BY 4.0, citées dans l'app.

## Base étudiée, non incluse
`yuhonas/free-exercise-db` a servi à vérifier la couverture des mouvements. Son contenu texte est sous Unlicense, mais son README prévient que les images ne doivent pas être supposées libres. **Aucune image et aucun texte de cette base ne sont dans KazFit.**

## Formules
- **1RM estimé** : moyenne d'Epley, `charge × (1 + reps ÷ 30)`, et de Brzycki, `charge × 36 ÷ (37 − reps)`, de 1 à 12 répétitions.
- **Calories** : équivalents métaboliques (MET) ; équations de l'ACSM pour la marche et la course ; rendement d'environ 24 % quand la puissance est connue. Toujours présentées comme une estimation.
- **Fréquence maximale** : Tanaka, `208 − 0,7 × âge`, modifiable.
- **Charge d'entraînement** : méthode de Foster, durée en minutes × ressenti sur 10.
- **Récupération musculaire** : règle propre à KazFit, la fatigue diminue de moitié toutes les 30 heures. C'est un repère, pas une mesure.
- **Bluetooth** : Heart Rate Service (0x180D) et Fitness Machine Service (0x1826), spécifications publiques du Bluetooth SIG.

## Outils de construction
XcodeGen (MIT), actions GitHub officielles. Rien de cela n'est inclus dans l'app.
