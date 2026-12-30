# Sécurité – Réviséo v0.7

## Périmètre

Le mode démo local conserve deux quiz **publics**. Le mode connecté exige une session Supabase, utilise les quiz publiés en base et enregistre chaque tentative côté serveur. Les exemples publiés dans GitHub ne sont pas un moyen de protéger des évaluations. Tous les futurs contenus privés devront être importés directement dans Supabase, jamais dans le dépôt ou le build.

L'application est destinée à la révision formative : une fois un quiz corrigé, l'élève peut connaître ses réponses et les utiliser pour réviser. Ce n'est pas une plateforme d'examen surveillé.

## Politique d'accès

- Inscription publique désactivée dans Supabase ; comptes créés manuellement à cette étape.
- Le trigger crée un rôle `student` quel que soit le contenu des métadonnées de compte. Le premier administrateur est désigné seulement dans le SQL Editor par le propriétaire du projet.
- RLS sur toutes les tables. Les rôles `anon` et `authenticated` ne disposent d'aucune permission d'écriture directe sur les tables de l'application.
- Un élève lit son profil et ses propres tentatives, les quiz publiés sans corrigés. Un administrateur peut lire les résultats des comptes ; l'écran « Suivi des élèves » est réservé aux administrateurs. Le rôle enseignant est réservé pour la suite.
- Le schéma `reviseo_private` ne doit pas être ajouté aux schémas exposés par la Data API. Les tables de corrigés n'accordent aucun SELECT aux utilisateurs.
- `submit_quiz` est une fonction publique invoker qui délègue à une fonction privilégiée dans le schéma privé. Celle-ci utilise exclusivement `auth.uid()`, vérifie l'existence du profil, le quiz publié, son numéro de version et la validité de toutes les réponses. Elle calcule le score, enregistre la tentative et renvoie la correction. Un identifiant de tentative rend les nouvelles tentatives réseau idempotentes.
- Le navigateur ne reçoit aucune clé secrète. Les seuls paramètres de build sont l'URL HTTPS du projet et une clé `sb_publishable_`. La compilation rejette les configurations partielles ou une clé d'un autre type.
- Les données d'un compte sont effacées de l'état de l'application à la déconnexion/changement de compte. L'authentification conserve sa session via le stockage prévu par Supabase ; le service worker ne précache que les fichiers statiques publics, jamais les résultats ni les appels API.

## Import administrateur

- La fonction `import_quiz` n'autorise l'écriture qu'à un profil `admin` vérifié côté serveur. Les refus d'accès ne dépendent pas de la visibilité du bouton. Toutes les valeurs importées sont validées indépendamment côté PostgreSQL (structure, types, tailles, unicités et références).
- L'import est transactionnel, sérialisé par verrou et ne remplace jamais une version existante. Les nouveaux libellés de taxonomie sont créés si nécessaire, les questions et corrigés sont stockés séparément. La publication intervient en dernier. Les élèves ne reçoivent pas les corrigés ni les tolérances numériques avant la soumission. Les réponses et corrigés sont stockés en JSONB typé ; le serveur contrôle les choix multiples, les booléens et les saisies numériques indépendamment du navigateur. Les interfaces v1 restent compatibles et les lecteurs v2 exigent une session authentifiée.
- Aucun fichier importé, corrigé privé ni brouillon n'est écrit dans le stockage local, envoyé à GitHub ou précaché. La prévisualisation est effacée en quittant l'écran.

## Rendu mathématique

Le texte d'origine n’est jamais inséré comme HTML. Seul le résultat de KaTeX est rendu comme balisage, avec commandes de confiance refusées, mode strict et limites de taille et d'expansion. Les erreurs sont affichées comme texte littéral. Les énoncés, options et corrections restent en base sous forme de texte ; la validation LaTeX de l’interface complète la validation du contrat existant sans modifier les droits d'accès. Les polices sont distribuées avec les fichiers statiques ; aucun service externe ne reçoit les formules.

## Suivi administrateur

- La liste des élèves ne contient que leur identifiant interne et leur nom affiché, jamais leur adresse électronique. Les trois RPC de suivi exigent le rôle `admin` vérifié côté serveur et ne modifient ni les RLS ni les tentatives.
- Les statistiques sont calculées sur toutes les tentatives du seul élève demandé ; les 100 tentatives les plus récentes sont renvoyées sans détail des réponses. Le détail est demandé séparément, uniquement pour une tentative de cet élève, et utilise la version historique du quiz.
- Aucun élève, enseignant ni utilisateur anonyme n'accède à ces RPC. La sélection, le détail et les réponses sont conservés seulement en mémoire et effacés au changement d'élève ou en quittant l'écran. Les requêtes obsolètes sont ignorées.

## Vérification

Exécuter les migrations dans l'ordre, puis `supabase/tests/security.sql` dans le SQL Editor du projet de développement. Le script teste trois identités fictives, dont deux élèves distincts, et crée une tentative ; tout est annulé par ROLLBACK. Après la migration v0.4, exécuter aussi `supabase/tests/import.sql` (refus des imports anonymes, élèves et enseignants ; import valide, version suivante, conservation des résultats, validations syntaxiques et sémantiques). Après la migration v0.5, rejouer ces deux suites puis `supabase/tests/question_types.sql` (types mixtes, lecteurs v1/v2, isolation des corrigés, contrôles d’import et de réponse, tolérance décimale et idempotence). Après la migration v0.7, rejouer les trois suites et `supabase/tests/student_progress.sql` (refus élèves/enseignants/anonymes, isolation de deux élèves, agrégats, ancienne version, absence de données et détail réservé à la tentative demandée). Tous les tests utilisent des données fictives annulées par ROLLBACK. Ne pas modifier le SQL de sécurité après lancement sans une nouvelle migration et une révision des tests.

Avant extension aux enseignants ou à des groupes universitaires, revoir les périmètres, la politique de conservation et les exigences de protection des données de l'établissement.

## Tirages aléatoires (v0.8)

- La table privée `pending_draws` est inaccessible en lecture et écriture directe aux comptes. Le RPC de démarrage requiert une session et n'utilise que l'identité authentifiée ; il renvoie uniquement les questions sélectionnées sans correction.
- Le serveur vérifie les identifiants exacts du tirage et la version du quiz avant de corriger. Il refuse les tirages inexistants, expirés, remplacés ou appartenant à un autre compte. Une soumission déjà enregistrée demeure idempotente.
- Le calcul de priorité utilise uniquement les tentatives terminées du compte courant dans le chapitre. Le catalogue ancien masque les banques afin que les clients antérieurs ne puissent pas essayer de répondre à la banque complète.
- Exécuter également `supabase/tests/random_draws.sql` après la migration 6 : équilibre, validation, absence de fuite, isolation, refus hors tirage, idempotence et historique.
