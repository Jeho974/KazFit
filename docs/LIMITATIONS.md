# Limites connues

## Signature
- L'app est livrée non signée. FlareStore décide des droits accordés : sans App Group, le widget reste en état neutre ; sans HealthKit, Apple Santé est indiquée comme indisponible. Tout le reste fonctionne.
- L'édition Lite n'a ni widget, ni Live Activity, ni Apple Santé. Les notifications locales annoncent la fin du repos.
- Changer de signature peut obliger à réinstaller, donc effacer les données : exportez une sauvegarde avant.

## Mesures
- Calories, 1RM, récupération et charge d'entraînement sont des estimations.
- Un trou de signal GPS n'est jamais comblé : la distance peut donc être sous-estimée.
- L'altitude vient du GPS de l'iPhone, lissée ; un dénivelé faible peut être sous-compté.
- La cadence vient des capteurs de mouvement et n'existe pas à vélo.

## Bluetooth
- Seuls les standards Heart Rate et FTMS sont lus. Une machine à protocole propriétaire ne sera pas trouvée.
- Les décodeurs sont testés avec des trames conformes à la spécification, pas avec toutes les machines du marché.
- KazFit ne règle jamais la vitesse, la pente ou la résistance d'une machine : c'est volontaire.

## Fonctionnement
- Si iOS ferme l'app pendant un minuteur, le temps reste juste à la réouverture, mais les annonces vocales s'arrêtent. Une notification signale la fin.
- La carte demande une connexion pour les zones jamais affichées. Le tracé, lui, est toujours enregistré.
- Tous les exercices ont une carte musculaire ; seuls les mouvements principaux ont une animation.
- Pas d'app Apple Watch, pas de synchronisation entre appareils.
