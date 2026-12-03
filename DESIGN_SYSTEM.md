# Système de design RENOVA

Le thème partagé est défini dans `lib/core/theme/renova_theme.dart`.

## Identité visuelle

- Bleu chantier profond : `#123B78` — confiance, expertise et structure.
- Ambre signalétique : `#FFB000` — actions prioritaires et éléments à remarquer.
- Émeraude : `#00A878` — progression et états positifs.
- Corail : `#F06449` — alertes et points d'attention.
- Bleu ciel : `#1688E8` — informations et actions secondaires.
- Violet : `#7655D8` — accent éditorial pour les futures vues analytiques.
- Fonds brume : `#F3F6FC` en clair et bleu profond en sombre.

## Principes d'interface

- Une hiérarchie visuelle immédiatement lisible : titres francs, chiffres importants, actions explicites.
- Des surfaces contrastées, des cartes généreuses, des rayons cohérents et des ombres discrètes.
- L'ambre est réservé aux actions primaires ; les couleurs d'état conservent une signification constante.
- Thèmes clair et sombre Material 3, formulaires confortables sur mobile et tablette.
- Les couleurs ne sont jamais le seul moyen de transmettre un état : libellés et icônes les accompagnent.
- L'interface reste en français et s'adapte aux petits écrans comme aux postes de bureau.

## Qualité et accessibilité

La police Manrope est déclarée comme famille de thème mais aucun fichier de police n'est embarqué pour l'instant ; Flutter utilise donc sa police de remplacement. Les formulaires d'authentification ont des transitions légères et les retours métier passent par le composant centralisé `RenovaFeedback`. Les illustrations de marque, animations globales, skeletons, préférences de mouvement réduit et audit complet des contrastes restent des chantiers de finition.
