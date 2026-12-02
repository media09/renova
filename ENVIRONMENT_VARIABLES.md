# Variables d’environnement

Copiez `.env.example.json` vers `.env.json`, puis remplacez la valeur de démonstration par la clé publishable du projet. `.env.json` est ignoré par Git.

```powershell
Copy-Item .env.example.json .env.json
flutter run --dart-define-from-file=.env.json
```

- `SUPABASE_URL` : `https://qfbrvvoblxcsryrdiinz.supabase.co` (URL fournie dans le brief).
- `SUPABASE_PUBLISHABLE_KEY` : clé publique publishable/anon à récupérer dans le tableau de bord du projet.

La clé publishable est destinée au client Flutter et ne remplace jamais les politiques RLS. N’ajoutez jamais une clé service-role, un secret de paiement ou un secret SMTP dans le fichier Flutter. L’Edge Function `create-site-invitation` utilise le contexte JWT de la personne connectée et les secrets gérés par Supabase.

Les liens d’authentification natifs utilisent le schéma `renova://auth-callback`. Enregistrez ce callback dans Supabase Auth > URL Configuration > Redirect URLs. Pour le Web, enregistrez également l’origine de déploiement.

L’Edge Function d’invitation requiert les variables Supabase standard `SUPABASE_URL` et `SUPABASE_ANON_KEY`. `RENOVA_INVITATION_URL` est optionnelle et permet de définir la route HTTPS de partage, par exemple `https://renova.example/invite`; sans elle, le service renvoie un lien natif `renova://site-invitation`. La route cliente `/invite` est aussi reconnue par l’application Web.
