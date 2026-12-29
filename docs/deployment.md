# Déploiement GitHub Pages — étape 2

## Construction et vérification

```sh
npm ci
npm test
npm run build
npm run test:pwa
```

Le build produit `dist/` : HTML, CSS, JS, manifeste, icônes et service worker généré. La base relative de Vite convient à un site hébergé dans un sous-répertoire comme `https://<compte>.github.io/reviseo/`.

Pour un essai local de la PWA (hors aperçu autonome) :

```sh
npm run preview
```

Ouvrir http://127.0.0.1:4173. L'aperçu autonome `preview.html` n'est pas installable, car l'installation PWA exige HTTPS ou localhost.

## Première publication

Dépôt public créé : https://github.com/sgol33/reviseo (source Pages réglée sur GitHub Actions). Il reste à pousser la branche locale `main` et à vérifier le premier workflow. L’adresse prévue est https://sgol33.github.io/reviseo/ ; elle n’est pas encore vérifiée.

1. Créer sur GitHub un dépôt **public vide** nommé `reviseo` (sans README initial ni licence automatique). Ne pas mettre de données personnelles, de vrais quiz privés ni de clés secrètes dans le dépôt.
2. Dans le dossier local, initialiser Git avec la branche principale `main`, ajouter les sources et les valider. Vérifier les fichiers avant le commit, en particulier le contenu de `content/examples`. `node_modules`, `dist` et les fichiers d'environnement secrets sont ignorés.
3. Associer le dépôt GitHub comme remote `origin` et pousser la branche `main`.
4. Dans GitHub, ouvrir Settings → Pages → Build and deployment → Source : **GitHub Actions**.
5. Le workflow `.github/workflows/deploy.yml` effectue les tests, compile le site et publie le contenu de `dist`. Si le premier lancement précède l'activation de Pages, relancer le workflow depuis l'onglet Actions, bouton Run workflow.

## Installation

- Android / Chrome : ouvrir l'URL HTTPS, puis « Installer » dans l'application (quand proposé) ou le menu du navigateur.
- iPhone / Safari : ouvrir l'URL, partager, « Sur l'écran d'accueil », puis Ajouter.

Les quiz publics de démonstration peuvent également fonctionner hors connexion après une première visite. Les versions connectées ne devront pas mettre en cache les données privées et les réponses élèves.

## Politique de cache

Le service worker est généré après Vite, avec une empreinte de révision qui dépend des fichiers de build et du worker. Il precache uniquement l'index, les ressources statiques compilées, le manifeste et les icônes. Les navigations vers l'entrée de l'application essaient d'abord le réseau ; hors ligne, elles peuvent récupérer le shell statique. Aucune réponse réseau n'est enregistrée dynamiquement. Les autres URL, requêtes POST, APIs Supabase et URL contenant des paramètres non prévus ne sont pas interceptées.

Un nouveau worker attend la fin de l'utilisation de l'ancien ; il ne force pas le rechargement d'un quiz en cours. Les anciens caches de Réviséo sont supprimés seulement pour ce sous-chemin.

## Validation restante avant étape 3

- Workflow GitHub Actions réussi.
- Ouverture de l'URL HTTPS déployée.
- Installation et quiz sur Android.
- Installation sur iOS si un appareil est disponible.
- Vérification d'une nouvelle publication.
