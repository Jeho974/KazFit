# Décisions

1. **Xcode 26.6 sur `macos-26`.** Dernière version stable de l'image (relevé du 30 décembre 2026, image 20261215). Xcode 27 existe sur une autre image ; le SDK iOS 26 suffit pour une cible iOS 26 et l'app fonctionne sur iOS 27. Le simulateur le plus proche de l'iPhone 18 Pro Max y est l'iPhone 17 Pro Max.
2. **Chaîne de publication inspirée du dépôt TiBaBa** (lecture seule) : IPA non signée, captures imprimées dans le journal.
3. **Deux cibles d'app** (`KazFit`, `KazFitLite`) plutôt qu'une IPA modifiée après coup : la version Lite ne lie pas du tout HealthKit.
4. **Identité.** Inspirée de la kaz créole : flamboyant (action), lagon (repos, cardio), soleil (records), basalte (fond sombre). La frise de lambrequins représente la semaine.
5. **Aucune dépendance tierce.**
6. **Jobs Mac sur `macos-26` (Apple Silicon).** Runner standard et gratuit pour un dépôt public. Le 30 décembre 2026, GitHub a d'abord annulé ces jobs faute de Mac disponibles (« capacity constraints »). `macos-26-intel` a servi de secours, mais il met une à deux heures par série et ralentit au point de faire échouer des tests justes. Si les Mac arm64 manquent de nouveau : créer la variable de dépôt `MAC` avec la valeur `macos-26-intel`. L'IPA produite est arm64 dans les deux cas.
7. **Séances stockées en documents JSON dans SwiftData.** Chaque enregistrement garde quelques colonnes de tri et un document `Codable` défini dans `KazFitCore`. La même structure sert à l'affichage, aux calculs testés sous Linux et à la sauvegarde.
8. **Tracé GPS en cours écrit ligne par ligne** dans un fichier ajouté en continu, puis rangé dans la base à la fin. Une fermeture brutale perd au plus un point.
9. **Schéma V1 jamais publié.** Il existe pour prouver la migration : un test crée une base V1, l'ouvre avec l'app et vérifie les données. Toute évolution suivra le même chemin.
10. **Base illisible.** L'en-tête SQLite est contrôlé avant l'ouverture. En cas d'échec, l'ancienne base reste en place, une copie part dans Documents et l'app ouvre une base neuve sous un autre nom.
11. **XcodeGen fixé par empreinte SHA-256**, sans Homebrew, qui le recompilait sur le runner Intel.
12. **Nom de produit distinct pour Lite** (`KazFitLite.app`), renommé `KazFit.app` à l'emballage : deux cibles ne peuvent pas produire le même fichier.
13. **Tous les points GPS bruts sont journalisés**, même rejetés. Relire le journal après une fermeture forcée redonne exactement le même suivi (testé).
14. **Un son muet garde l'app active** pendant un minuteur, pour que les annonces partent écran verrouillé. Les notifications restent le filet de sécurité.
15. **Phases développées ensemble.** Les écrans des phases 1 à 7 dépendent des mêmes objets ; ils ont été écrits d'un bloc pendant que GitHub manquait de Mac, puis vérifiés par la CI.
16. **Rien d'iOS ne s'exécute dans une fermeture liée au fil principal par défaut.** Le projet isole tout le code sur le fil principal ; une fermeture confiée à iOS et appelée ailleurs ferme alors l'app. C'est arrivé avec les couleurs, calculées par iOS hors de ce fil pour le chrono de séance (relevé par un rapport de plantage en CI, corrigé, test ajouté). Ces fermetures sont marquées `@Sendable`.
17. **Audio sur une file à part.** Activer ou libérer la session audio attend le système : jamais sur le fil de l'interface.
18. **`TARGETED_DEVICE_FAMILY` sur chaque cible.** XcodeGen met « 1,2 » (iPhone et iPad) au niveau de la cible, ce qui l'emporte sur le réglage du projet. La 1.0.0 est partie ainsi. Le contrôle des IPA vérifie désormais ce champ.
