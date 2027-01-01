# Réviséo — Révisions scolaires

Version 0.9.0 (flashcards). PWA Vue 3 / TypeScript pour GitHub Pages, avec mode connecté Supabase et mode de démonstration explicite sans configuration.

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
- Questions à choix unique et multiples, vrai/faux et réponse numérique avec tolérance configurable ; navigation et modification des réponses avant validation.
- Correction détaillée, note, historique et nouvelle tentative.
- Banques de questions : tirage aléatoire sans doublon équilibré par compétence, avec priorité légère aux erreurs antérieures.
- Formules LaTeX dans les contenus textuels du quiz, avec KaTeX et polices locales.
- Import de quiz JSON par un administrateur : aperçu, validation serveur, publication et versionnement.
- Suivi administrateur : sélection du compte élève, statistiques par chapitre et compétence, historique et détail des erreurs sur la version réellement passée.
- Flashcards : paquets chronologiques, quatre niveaux, révision intégrale et retour des erreurs, phrases à trous variables, paliers et suivi des élèves. Voir [le guide flashcards](docs/flashcards.md).
- Deux quiz publics de démonstration pour la seconde : SES et physique-chimie.

En mode démo sans configuration, les résultats sont temporaires et les deux exemples sont publics. En mode connecté, chaque compte possède son espace, son catalogue de quiz publiés et ses résultats enregistrés. La correction est effectuée dans PostgreSQL. Voir [la mise en place Supabase](docs/supabase.md) et [la sécurité](docs/security.md).

## Structure

- `src/engine/` : types, validation et règles de notation sans Vue.
- `src/views/` et `src/components/` : interface.
- `src/presentation/` : rendu sécurisé des formules, indépendant de la notation.
- `src/services/` : adaptateurs démo/Supabase et authentification.
- `supabase/migrations/` : tables, sécurité RLS, fonctions et exemples publics.
- `supabase/tests/` : vérifications d’intégration de sécurité.
- `content/schema/` : contrat JSON.
- `content/examples/` : exemples publics fictifs uniquement.
- `tests/unit/` : tests de notation et de cohérence (formats JSON 1 et 2).
- `src/pwa/` et `public/` : installation, worker et ressources PWA.
- `.github/workflows/` : tests et déploiement GitHub Pages.
- `docs/` : documentation.

Voir [le format des quiz](docs/quiz-format.md), [l'architecture](docs/architecture.md) et [la feuille de route](docs/roadmap.md) et [le déploiement](docs/deployment.md).
