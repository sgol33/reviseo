# Supabase – étapes 3 à 6b.1

1. Créer un projet **Free**, idéalement dans une région Union européenne. Choisir et conserver un mot de passe de base de données fort ; ne le transmettre à personne.
2. Dans Authentication → configuration des fournisseurs, désactiver les nouvelles inscriptions (email/mot de passe activé). Ne pas activer les inscriptions sociales ou l'authentification anonyme. Dans URL Configuration, définir l'adresse HTTPS officielle de l'application (GitHub Pages) comme Site URL.
3. Dans SQL Editor, exécuter `supabase/migrations/202612290001_initial.sql` puis `202612290002_demo.sql`, une seule fois chacun et dans cet ordre. Ensuite exécuter `supabase/tests/security.sql`. Pour la version 0.4, exécuter ensuite `202612290003_import.sql` puis `supabase/tests/import.sql`. Pour la version 0.5, exécuter ensuite `202612290004_question_types.sql` une seule fois, avant le déploiement frontend, puis rejouer les deux suites SQL précédentes (versions actuelles) et `supabase/tests/question_types.sql`. La migration préserve les anciens résultats, corrigés et accès des clients v1. Pour la version 0.7, exécuter ensuite `202612300005_student_progress.sql` une seule fois avant de déployer le frontend ; rejouer les trois suites précédentes puis `supabase/tests/student_progress.sql`. Les fonctions de suivi sont en lecture seule et ne modifient aucune tentative. Pour v0.8, exécuter ensuite `202612300006_random_draws.sql` une seule fois avant le déploiement, puis les quatre suites précédentes et `supabase/tests/random_draws.sql`. Les anciens quiz et résultats restent inchangés.
4. Dans Authentication → Users, créer manuellement deux comptes email/mot de passe et les confirmer ; ne jamais inscrire les mots de passe dans le dépôt. Le trigger associe un profil élève à chaque compte.
5. Pour désigner le premier administrateur, utiliser son UUID dans SQL Editor :

```sql
update public.profiles
set role='admin', display_name='Administrateur'
where user_id='UUID_DU_COMPTE_ADMIN';
```

Personnaliser aussi le nom affiché de l'élève si souhaité. Ne jamais donner un rôle à partir des métadonnées d'authentification.

6. Dans Settings → API Keys, copier seulement l'URL du projet et la clé **Publishable**, commençant par `sb_publishable_`. Ne jamais copier la clé secrète, service_role ou le mot de passe de la base dans une variable `VITE_`.
7. Remplir `.env.local` (non suivi par Git) à partir de `.env.example` pour les essais locaux. Configurer sur GitHub : Settings → Secrets and variables → Actions → Variables, deux variables de dépôt `VITE_SUPABASE_URL` et `VITE_SUPABASE_PUBLISHABLE_KEY`. Elles sont volontairement publiques du point de vue du navigateur, les accès réels sont imposés par la RLS.
8. Exécuter `npm test && npm run build && npm run test:pwa`. Pousser les modifications et vérifier le workflow GitHub Pages et la connexion de chacun des deux comptes.

Les vrais contenus peuvent être importés depuis l'espace administrateur de Réviséo (format JSON 1 ou 2 à partir de la version 0.5). En cas d'absence de configuration Supabase, le build reste en mode démo explicite ; il n'accède à aucune donnée privée. Configurer l'envoi d'emails personnalisé avant une ouverture à des inscriptions ou réinitialisations autonomes ; ce prototype utilise uniquement la connexion de comptes créés manuellement.
