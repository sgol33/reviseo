# Architecture de Réviséo

## Prototype

Le moteur est indépendant de l'interface et du contenu. Il reçoit des structures typées, vérifie les relations entre questions, propositions et réponses, et produit un résultat déterministe.
Vue rend le catalogue, les questions et les corrections. L'adaptateur de catalogue valide le contenu importé à partir de fichiers JSON. Les écrans ne connaissent pas l'origine des données.

Le projet utilise Vite, Vue 3, TypeScript, Ajv et des tests unitaires natifs Node.js. Le style repose sur CSS responsive sans dépendance de mise en page. Les fichiers d'exemple ne contiennent pas de données personnelles.

## Cible

GitHub Pages hébergera uniquement les artefacts compilés. GitHub Actions automatisera le déploiement. Le manifeste et le service worker sont adaptés au sous-chemin GitHub Pages. Une génération native du service worker après Vite évite l'ajout d'une dépendance PWA. Vue Router en mode hash pourra être ajouté lorsque la navigation justifiera des URL distinctes.

Supabase fournira Auth, PostgreSQL, Storage et des fonctions sécurisées. Les tables RLS seront testées avec au moins deux identités élèves et une identité enseignant. Les permissions ne devront jamais dépendre seulement d'un composant Vue.

Les tables de contenu distingueront les quiz, leurs versions, les questions et les corrigés protégés. Les tentatives pointeront vers une version immuable. Les élèves ne liront pas les corrigés à l'avance ; les fonctions côté base corrigeront les tentatives et limiteront l'accès aux résultats.

Le code client actuel est un **prototype d'entraînement public** et sa méthode de correction locale ne sera pas utilisée pour protéger ou noter des évaluations réelles. Le cache PWA ne devra pas conserver les données personnelles ou les quiz privés dans la première version connectée.

## Étape 3 – mode connecté

Le contrat `PublicQuiz` ne contient ni réponse correcte ni explication. Les écrans passent par `QuizRepository`, avec un adaptateur local public et un adaptateur Supabase. Le catalogue ne charge que les métadonnées ; les questions sont obtenues à la demande. Les tentatives sont calculées et enregistrées transactionnellement via PostgreSQL, et les corrections sont renvoyées dans `QuizResult`. L'historique est lu avec les politiques RLS. Voir [sécurité](security.md).
