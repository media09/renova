# Système de design

Le thème initial est défini dans `lib/core/theme/renova_theme.dart`.

- Bleu nuit : `#101C2C`
- Or architectural : `#D9A441`
- Brume : `#E9EEF3`
- Émeraude : `#20A783`
- Thèmes clair et sombre basés sur Material 3.
- Champs arrondis, cartes sobres et boutons cohérents.
- Interface française et mise en page adaptative mobile/desktop.

La police Manrope est déclarée comme famille de thème mais aucun fichier de police n’est embarqué pour l’instant; Flutter utilisera sa police de remplacement. Les formulaires d’authentification disposent de transitions légères et les retours métier utilisent une snackbar centralisée avec icône et couleur sémantique. Les animations globales, skeletons, illustrations, états réduits en mouvement et adaptation complète à l’accessibilité restent à réaliser.
