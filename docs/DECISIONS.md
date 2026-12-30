# Décisions

1. **Xcode 26.6 sur `macos-26`.** Dernière version stable de l'image (relevé du 30 décembre 2026, image 20261215). Xcode 27 existe sur une autre image ; le SDK iOS 26 suffit pour une cible iOS 26 et l'app fonctionne sur iOS 27. Le simulateur le plus proche de l'iPhone 18 Pro Max y est l'iPhone 17 Pro Max.
2. **Chaîne de publication inspirée du dépôt TiBaBa** (lecture seule) : IPA non signée, captures imprimées dans le journal.
3. **Deux cibles d'app** (`KazFit`, `KazFitLite`) plutôt qu'une IPA modifiée après coup : la version Lite ne lie pas du tout HealthKit.
4. **Identité.** Inspirée de la kaz créole : flamboyant (action), lagon (repos, cardio), soleil (records), basalte (fond sombre). La frise de lambrequins représente la semaine.
5. **Aucune dépendance tierce.**
6. **Tous les jobs Mac sur `macos-26-intel`.** Runner standard et gratuit pour un dépôt public. Le 30 décembre 2026, GitHub a annulé cinq jobs `macos-26` jamais démarrés, faute de Mac arm64 (« capacity constraints »), alors que les Mac Intel démarraient aussitôt. L'IPA produite reste arm64. Si l'annotation « The job was not acquired by Runner » apparaît, relancer : le code n'est pas en cause.
7. **Séances stockées en documents JSON dans SwiftData.** Chaque enregistrement garde quelques colonnes de tri et un document `Codable` défini dans `KazFitCore`. La même structure sert à l'affichage, aux calculs testés sous Linux et à la sauvegarde.
8. **Tracé GPS en cours écrit ligne par ligne** dans un fichier ajouté en continu, puis rangé dans la base à la fin. Une fermeture brutale perd au plus un point.
