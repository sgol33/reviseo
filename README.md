# Réviséo — Révisions scolaires

Version de démonstration 0.2 (étape 2). Application Vue 3 / TypeScript, PWA préparée pour GitHub Pages, future connexion Supabase.

## Démarrer

Prérequis : Node.js >= 22.18 et npm. Dans ce dossier :

```sh
npm install
npm run dev
```

Ouvrir l'adresse locale affichée (habituellement http://127.0.0.1:5173).

```sh
npm test       # tests unitaires du moteur (Node.js)
npm run build  # contrôle TypeScript, compilation et service worker
npm run test:pwa # tests des fichiers PWA et du cache (après le build)
npm run preview
npm run preview:file # aperçu autonome dans dist/preview.html, sans serveur
```

Pour un aperçu local sans démarrer de serveur, exécuter `npm run preview:file` puis ouvrir `dist/preview.html` dans le navigateur. Ce fichier autonome est destiné uniquement au prototype ; il ne remplace ni l’hébergement ni la PWA.

## Fonctionnalités du prototype

- Catalogue organisé par niveau et matière à partir de quiz JSON.
- Questions à choix unique, navigation et modification des réponses avant validation.
- Correction détaillée, note et nouvelle tentative.
- Deux quiz publics de démonstration pour la seconde : SES et physique-chimie.

Les résultats sont temporaires. Pas de compte ni de base de données. Le manifeste et le service worker sont prêts pour une installation PWA depuis HTTPS ou localhost ; le déploiement GitHub Pages doit être activé sur le dépôt. Les réponses correctes des exemples sont visibles dans le code de démonstration ; ce fonctionnement ne doit pas servir pour des quiz privés ou évaluations.

## Structure

- `src/engine/` : types, validation et règles de notation sans Vue.
- `src/views/` et `src/components/` : interface.
- `src/services/catalog.ts` : adaptateur de catalogue, à remplacer par Supabase.
- `content/schema/` : contrat JSON.
- `content/examples/` : exemples publics fictifs uniquement.
- `tests/unit/` : tests de notation et de cohérence.
- `src/pwa/` et `public/` : installation, worker et ressources PWA.
- `.github/workflows/` : tests et déploiement GitHub Pages.
- `docs/` : documentation.

Voir [le format des quiz](docs/quiz-format.md), [l'architecture](docs/architecture.md) et [la feuille de route](docs/roadmap.md) et [le déploiement](docs/deployment.md).
