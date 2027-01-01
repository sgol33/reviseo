# Flashcards — Réviséo 0.9

## Installation / publication

1. Dans le SQL Editor Supabase du projet Réviséo, exécuter une seule fois
   `supabase/migrations/202701010007_flashcards.sql` après les migrations 001–006.
   La migration est additive : elle ne modifie pas les tables ni la notation des quiz existants.
2. Publier cette version du code dans le dépôt GitHub Pages comme d'habitude.
3. En tant qu'administrateur, ouvrir **Flashcards → Importer des paquets JSON**.
   Sélectionner le fichier local privé `imports.local/anglais-janvier-2027-flashcards.json`,
   vérifier l'aperçu, puis publier. Il contient les paquets du cahier et six paquets
   de mots de liaison (I–III, IV, V, VI, VII et VIII–XII). La partie IV est marquée « À travailler ».
4. L'élève se connecte et trouve **Flashcards** sur l'accueil. Les scores
   sont synchronisés avec son compte ; le suivi en lecture est accessible à l'administrateur
   depuis **Flashcards → Suivi des élèves**.

Pour tester hors publication, générer l'aperçu autonome en mode démo :
`VITE_SUPABASE_URL='' VITE_SUPABASE_PUBLISHABLE_KEY='' npm run preview:file`.
Ouvrir `dist/preview.html` dans le navigateur, puis **Flashcards → Tester un fichier
JSON (démo)** et choisir le JSON privé. Les paquets et résultats sont temporaires.

Le contenu de l'élève reste dans `imports.local/` (ignoré par Git) et dans Supabase,
pas dans le bundle public. Le JSON et le générateur local ne doivent pas être ajoutés au dépôt.
Les comptes authentifiés peuvent lire les paquets publiés comme pour les quiz.
Une nouvelle version d'un paquet doit conserver son `id` et augmenter `version` ;
elle possède un historique séparé. Les versions antérieures sont conservées.
Si la première banque de janvier (paquet V–XII inclus) a déjà été importée,
utiliser uniquement `imports.local/anglais-link-words-v-vii-update.json` :
l'ancien paquet regroupé est remplacé par sa version 2 (VIII–XII) et trois
nouveaux paquets V, VI et VII sont ajoutés. Si aucune banque n'a été importée,
utiliser le fichier complet de janvier.

## Règles d'entraînement

- Niveau 1 : recto-verso, autoévaluation dans les deux sens.
- Niveau 2 : QCM dans les deux sens, choix mélangés, synonymes visibles selon le tirage.
- Niveau 3 : écriture du mot anglais. Synonymes explicitement autorisés ; insensible à
  la casse, aux espaces multiples, aux apostrophes typographiques ; l'orthographe compte.
- Niveau 4A : phrase à trou et indice français ; 4B : phrase seule, réponses du cours.
  Le contexte peut admettre d'autres formulations anglaises absentes du corrigé :
  ce mode est un entraînement, et non une évaluation linguistique exhaustive.
- Tous les mots sont présentés une première fois, quelle que soit leur maîtrise passée.
  Les erreurs sont réinsérées à la fin de la file. Après le premier passage, l'élève peut
  enregistrer son score ou continuer jusqu'à avoir trouvé toutes les réponses.
- Le score compte seulement les premières réponses correctes. Les révisions générales
  alimentent aussi les scores de chaque paquet et les variantes non vues sont prioritaires.
- Bronze 60 %, Argent 80 %, Or 90 %, Platine 100 % ; Diamant : 100 % aux niveaux
  3 et 4B à au moins deux dates différentes pour chacun.
- Les scores des flashcards sont des données d'auto-entraînement corrigées côté client,
  non certifiées (contrairement aux quiz qui sont corrigés côté serveur).
- Les répétitions ne font appel à aucun service IA payant. La synthèse vocale dépend
  du navigateur et des voix installées. L'audio est désactivé par défaut ;
  l'élève peut choisir une voix anglaise explicitement, essayer son débit et
  activer la lecture. Les voix en ligne sont signalées ; aucune voix française
  ou voix par défaut n'est utilisée à la place.

## Format JSON (version 1)

```json
{
  "schemaVersion": 1,
  "decks": [{
    "id": "en-demo",
    "version": 1,
    "period": "2027-01 · Janvier",
    "title": "Everyday activities",
    "educationLevel": "Seconde",
    "subject": "Anglais",
    "priority": true,
    "cards": [{
      "id": "read",
      "en": ["to read", "read"],
      "fr": ["lire"],
      "examples": [{
        "id": "p01",
        "text": "I like to _____ before bed.",
        "answers": ["read"],
        "hint": "lire"
      }]
    }]
  }]
}
```

`priority`, `note` sur la carte et `hint` sur la phrase sont facultatifs. Chaque phrase
a un seul marqueur `_____`. Les réponses acceptées sont spécifiques à la phrase
(adjectif comparatif, forme conjuguée, construction du connecteur, etc.).

## Contrôles

`npm test`, `npm run build`, `npm run test:pwa`.

Exécuter également `supabase/tests/flashcards.sql` sur un projet de développement
pour vérifier l'isolation des résultats, le contrôle d'accès et les permissions admin.
Ce test est transactionnel et annule les données de test.
