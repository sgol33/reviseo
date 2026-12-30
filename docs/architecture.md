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

## Étape 4 – import administrateur

`AdminImportView` utilise le même schéma JSON que les exemples. `parseQuizImport` vérifie le texte fourni et les invariants. `publishQuiz` appelle la RPC `import_quiz` ; son implémentation privée vérifie le rôle administrateur, valide le contrat JSON et publie le quiz de manière atomique. Un identifiant stable et des numéros de version consécutifs empêchent tout écrasement des anciens résultats. Les contenus importés n'entrent jamais dans le moteur ni dans la compilation publique.


## Étape 5a – types de questions

Le format JSON v2 étend v1 sans en changer les quiz existants. `QuestionInput` sélectionne le contrôle adapté à chaque type ; la notation locale et les fonctions PostgreSQL appliquent les mêmes règles (choix multiples sans crédit partiel, booléens, comparaison numérique décimale à tolérance absolue). Les réponses et les corrigés utilisent un type JSONB ; les anciens lecteurs de catalogue/quiz restent disponibles pour le format v1. Les lecteurs v2 n'exposent ni solution, ni explication, ni tolérance avant correction. Aucun ajout de dépendance pour ces nouveaux types.


## Étape 5b.1 – LaTeX

Le composant `MathText` et le module `src/presentation/math.ts` rendent les formules dans les champs textuels existants. Les formules ne modifient pas les structures, les RPC ni les règles de notation. KaTeX produit du HTML accompagné de MathML ; le texte ordinaire est échappé par Vue. Les fonts KaTeX font partie des actifs publics précachés. La validation de présentation signale les erreurs avant publication dans l'espace administrateur.


## Étape 6a – suivi des élèves

`AdminProgressView` reçoit trois fonctions de lecture de `src/services/progress.ts`. Les RPC `list_students`, `get_student_progress` et `get_student_attempt` imposent le rôle administrateur en base ; les règles de notation ne changent pas. Les agrégats portent sur les questions corrigées de toutes les tentatives, rattachées à leur version immuable. Une question associée à plusieurs compétences compte une fois dans chacune ; les taux globaux restent pondérés par les questions, pas par les compétences. Les 100 dernières tentatives sont présentées, avec les écarts en points de pourcentage uniquement à version identique. Le détail des erreurs est chargé à la demande. Les indicateurs pédagogiques sont descriptifs : moins de 3 réponses, à confirmer ; sinon, bonne réussite à partir de 80 %. Aucune prescription automatique ni nouvelle donnée personnelle stockée.
