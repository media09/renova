# Progression RENOVA

## Avancées de cette reprise

- Lecture du statut, des notes de progression, de l’architecture et du brief source.
- Client officiel Supabase, configuration de compilation, auth française et onboarding reliés au SDK.
- Migration initiale du socle multi-tenant/RLS, Storage privé, invitations vérifiées, jalons, rapports versionnés et audit.
- Organisation, projets et chantiers reliés au backend via dépôt typé.
- Invitation propriétaire configurable, partage de lien et acceptation via lien profond natif/Web; consultation de rapports officiels versionnés, accusés de réception et observations.
- Module de tâches de chantier ajouté avec échéances, priorités, statuts, création depuis l’application et protections RLS.
- Socle de comptabilité double entrée ajouté : comptes distincts par organisation, écritures et lignes liées, fonction transactionnelle qui rejette les journaux déséquilibrés, et test pgTAP structurel.
- Catalogue de 25 calculateurs/conversions et moteur de formules avec tests.
- Build Web réussi avec les variables d’exemple.

## Vérification à reprendre

`flutter analyze` et `deno check` des deux fonctions réussis après le module planning; `flutter test` (11 tests) réussi. Le build Web réussi précédait le planning. Le build Android a échoué après 422 s faute d’espace disque; libérer l’espace puis refaire les builds. Les tests pgTAP restent en attente d’un moteur Postgres local. La clé publishable live n’est pas fournie.

## Prochaine suite

1. Libérer l’espace disque puis refaire le build Web et le build Android.
2. Exécuter les migrations et tests RLS dès que Docker/Supabase local est disponible.
3. Ajouter dépendances/Gantt, jalons et gestion des médias de rapport.
4. Ajouter une interface de journal comptable branchée au RPC sécurisé, puis les flux DQE/devis/factures/paiements.
5. Continuer les autres domaines sans marquer la plateforme terminée avant vérification complète.
