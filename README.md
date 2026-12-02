# RENOVA

Application Flutter française de gestion de projets et chantiers du bâtiment, reliée à Supabase. Le produit est en cours de développement : consultez [PROJECT_STATUS.md](PROJECT_STATUS.md) pour les limites et prochaines tâches exactes.

## Configuration

```powershell
Copy-Item .env.example.json .env.json
# Remplacez SUPABASE_PUBLISHABLE_KEY par la clé publishable du projet.
flutter pub get
flutter run --dart-define-from-file=.env.json
```

La clé service-role ne doit jamais être utilisée par Flutter. Appliquez d’abord la migration et testez les politiques : `supabase start`, `supabase db reset`, `supabase db test`.

## Modules en place

Authentification/profil, base multi-tenant, organisations, projets, chantiers, une calculatrice BTP et les migrations initiales d’invitation/rapports. Comptabilité, portail propriétaire complet et les autres domaines sont toujours en cours; la base Supabase live n’est pas configurée.
