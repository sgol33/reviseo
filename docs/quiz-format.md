# Format JSON des quiz

## Versions 1 et 2 (import administrateur)

Le contrat est formalisé par `content/schema/quiz.schema.json` (JSON Schema Draft 7).
Le catalogue local charge automatiquement les fichiers JSON de `content/examples/` puis les valide avec Ajv et les règles de cohérence du moteur.

| Champ | Signification |
| --- | --- |
| schemaVersion | Version du format d'échange : 1 (choix unique) ou 2 (tous types) |
| id | Identifiant stable du quiz, unique dans le catalogue |
| version | Version du contenu ; commencer à 1 |
| title | Titre affiché |
| educationLevel | Libellé du niveau scolaire |
| subject | Libellé de la matière |
| chapter | Libellé du chapitre |
| difficulty | Entier de 1 à 4 |
| description | Description facultative |
| questions | Tableau de 1 à 100 questions |
| drawCount | Facultatif (format 2, Réviséo ≥ 0.8) : nombre de questions tirées, strictement inférieur à la taille de la banque |

### Choix unique (`single_choice`, v1 et v2)

```json
{
  "id": "q1",
  "type": "single_choice",
  "prompt": "Quel est le résultat de 2 × 3 ?",
  "options": [
    { "id": "a", "text": "5" },
    { "id": "b", "text": "6" },
    { "id": "c", "text": "8" }
  ],
  "answer": "b",
  "explanation": "2 × 3 = 6.",
  "skills": ["multiplication"]
}
```

### Choix multiples (`multiple_choice`, v2)

```json
{
  "id": "q2",
  "type": "multiple_choice",
  "prompt": "Quels nombres sont pairs ?",
  "options": [
    { "id": "a", "text": "2" },
    { "id": "b", "text": "3" },
    { "id": "c", "text": "4" }
  ],
  "answer": ["a", "c"],
  "explanation": "2 et 4 sont des multiples de 2.",
  "skills": ["parite"]
}
```

La réponse est un tableau non vide d'identifiants distincts des bonnes propositions. L'ordre est indifférent ; il faut sélectionner toutes les bonnes propositions et aucune mauvaise. Pas de crédit partiel.

### Vrai/faux (`true_false`, v2)

```json
{
  "id": "q3",
  "type": "true_false",
  "prompt": "Tout nombre premier est impair.",
  "answer": false,
  "explanation": "2 est un nombre premier pair.",
  "skills": ["nombres-premiers"]
}
```

La réponse est un booléen JSON (`true` ou `false`, sans guillemets). Ne pas ajouter de champ `options` : les deux choix sont générés automatiquement.

### Réponse numérique (`numeric`, v2)

```json
{
  "id": "q4",
  "type": "numeric",
  "prompt": "Calculer la résistance pour U = 12 V et I = 0,7 A.",
  "answer": 17.14,
  "tolerance": 0.01,
  "unit": "Ω",
  "explanation": "R = U / I = 12 / 0,7 ≈ 17,14 Ω.",
  "skills": ["loi-ohm"]
}
```

- `answer` et `tolerance` sont des nombres JSON, avec un point décimal, sans guillemets. La tolérance est **absolue**, positive ou nulle ; elle vaut 0 si elle est omise. La réponse est correcte si l'écart absolu à la valeur attendue est inférieur ou égal à cette tolérance (dans l'exemple : de 17,13 à 17,15 inclus).
- L'élève peut saisir un nombre décimal avec une virgule ou un point, éventuellement signé ou en notation scientifique (`1.5e-3`). La saisie est limitée à 64 caractères. Les valeurs sont 0 ou de valeur absolue comprise entre 10⁻¹⁰⁰ et 10¹⁰⁰. Les fractions, expressions et unités saisies dans le champ numérique ne sont pas analysées.
- `unit` est une chaîne facultative de 1 à 40 caractères, affichée à côté du champ. Elle n'est pas à saisir et aucune conversion automatique n'est effectuée. Ne pas ajouter de champ `options`.
- Les comparaisons utilisent l'arithmétique décimale, sans erreur d'arrondi binaire aux bornes de la tolérance. Dans le fichier d'import, utiliser des constantes numériques de précision usuelle (le fichier est parsé par JavaScript).

### Règles communes

- Les identifiants de question sont uniques dans un quiz.
- Les identifiants de proposition sont uniques dans une question.
- Pour les questions à choix, `answer` contient le ou les identifiants des bonnes propositions, jamais leur position.
- Les identifiants suivent le format en minuscules décrit dans le schéma.
- Les corrections et les énoncés sont du texte, pas du HTML.
- Le quiz vaut un point par question, sans pénalité. Il doit être complet avant correction.
- Les difficultés sont progressives : 1 découverte, 2 application, 3 consolidation, 4 synthèse.

## Formules mathématiques (Réviséo 0.6 et versions suivantes)

Utiliser les délimiteurs LaTeX explicites `\(...\)` (formule dans le texte) et `\[...\]` (formule centrée sur sa propre ligne). En JSON, chaque antislash est doublé.

Par exemple :

```json
{
  "id": "q1",
  "type": "single_choice",
  "prompt": "Calculer \\(\\frac{1}{2}+\\frac{1}{3}\\).",
  "options": [
    { "id": "a", "text": "\\(\\frac{2}{5}\\)" },
    { "id": "b", "text": "\\(\\frac{5}{6}\\)" }
  ],
  "answer": "b",
  "explanation": "On utilise le dénominateur commun 6 : \\[\\frac{3}{6}+\\frac{2}{6}=\\frac{5}{6}.\\]",
  "skills": ["fractions"]
}
```

- Les champs `title`, `description`, `prompt`, `options[].text` et `explanation` acceptent du texte et du LaTeX. Les libellés de taxonomie et les unités restent du texte simple.
- Le format JSON reste en version 1 ou 2 : aucun nouveau champ ni migration SQL. Les anciennes versions de l'application affichent le source LaTeX en texte brut ; actualiser Réviséo avant de commencer ces quiz.
- Les délimiteurs `$` et `$$` ne sont pas interprétés pour éviter de modifier les textes déjà existants. Utiliser uniquement les deux délimiteurs ci-dessus.
- KaTeX rend les formules avec les polices intégrées à la PWA, sans service tiers. Ce n'est pas un compilateur LaTeX complet : seules les commandes mathématiques reconnues par KaTeX sont acceptées ; les commandes d'inclusion d'images, de liens, de HTML et d'accès à des ressources externes sont refusées. Une formule est limitée à 2 000 caractères, avec expansion des macros et taille bornées.
- La prévisualisation indique les champs dont les formules sont illisibles et bloque la publication depuis l'interface tant qu'ils ne sont pas corrigés. Un ancien contenu ou un import RPC direct contenant une formule invalide reste lisible sous forme de source (signalée), sans interpréter de HTML brut.
- Le LaTeX ne change pas la notation : les réponses numériques restent des nombres, les choix restent identifiés par leurs identifiants. Il n'y a pas de moteur de calcul symbolique.

Un exemple complet de quatre questions figure dans `tests/fixtures/latex-quiz.json`.

## Importer dans Réviséo

1. Connecte-toi avec le compte administrateur et ouvre **Importer un quiz**.
2. Sélectionne un fichier `.json` (1 Mio au maximum) ou colle le contenu. Un fichier = un quiz.
3. Vérifie le résumé et les questions, puis clique sur **Publier le quiz**. Le serveur valide à nouveau toutes les données et le quiz devient disponible pour tous les comptes connectés.
4. Pour une nouvelle version, garde le même `id`, le même niveau, la même matière et le même chapitre ; augmente `version` exactement de 1. La version précédente et ses résultats sont conservés. Une tentative non terminée sur l’ancienne version devra être recommencée.

Les libellés de niveau, matière et chapitre sont libres ; leur casse et leurs espaces périphériques sont ignorés pour la correspondance avec les libellés existants. Un nouveau libellé crée une entrée dans la taxonomie. Utiliser les mêmes libellés (accents inclus) pour regrouper les quiz. Pour une nouvelle matière ou un nouveau chapitre, ne modifier ni le code ni la base manuellement. Un même identifiant de quiz ne peut pas être déplacé de chapitre par import.

Chaque champ de texte est limité à 4 000 caractères, chaque question à choix à 2–8 propositions ; chaque question comporte 1–20 compétences distinctes. Les identifiants utilisent 1–80 caractères minuscules sans espaces (lettres ASCII, chiffres, tirets et underscores). Aucun champ supplémentaire n’est accepté. La taille du JSON transmis (sous la représentation de PostgreSQL) doit aussi rester sous 1 Mio.

Seuls les exemples publics sont inclus dans le code source. Les quiz privés doivent rester hors du dépôt et être importés directement depuis l’application. Les anciens quiz de version de format 1 restent valides sans modification. Utiliser `schemaVersion: 2` pour mélanger librement les quatre types de questions. Les clients antérieurs à Réviséo 0.5 ne voient que les quiz actifs de format 1 ; ils doivent être actualisés pour accéder aux quiz de format 2. Un exemple complet est disponible dans `tests/fixtures/mixed-quiz.json`. Les illustrations sont prévues pour l’étape suivante.


### Organiser des séries progressives dans le catalogue (v0.7.1)

Pour que les niveaux d'une même série soient placés côte à côte, garder le même titre de base et le même chapitre, puis ajouter au besoin le suffixe « – Niveau n » (n de 1 à 4, identique au champ `difficulty`). Par exemple « Acte I » et « Acte I – Niveau 2 ». Chaque niveau est un nouveau quiz avec son propre identifiant et sa propre version de contenu. Les chapitres et les séries conservent leur ordre de première apparition dans le catalogue ; au sein d'une série, les difficultés sont croissantes. Ce classement visuel ne modifie pas les données en base et n'impose aucun prérequis.

## Banques de questions (Réviséo ≥ 0.8)

Ajouter `"drawCount": 8` au niveau racine d'un quiz de format 2 contenant par exemple 20 questions. Chaque tentative propose huit questions distinctes. Si le champ est absent, toutes les questions restent obligatoires comme précédemment. Pour une banque, sa valeur est un entier de 1 à 99 strictement inférieur au nombre de questions.

- Le tirage s'effectue côté serveur au démarrage. Il couvre autant de compétences principales que possible (première entrée du tableau `skills`) et privilégie légèrement les compétences moins bien maîtrisées à travers les tentatives antérieures du chapitre. Les autres compétences servent aux statistiques et au calcul des erreurs.
- Rédiger des questions autonomes : une question ne doit jamais dépendre de la réponse à une autre question. Le sous-ensemble conserve l'ordre pédagogique de la banque et l'ordre des propositions.
- Des questions peuvent revenir d'une tentative à l'autre. Le score et l'historique correspondent uniquement aux questions réellement posées.
- Un nouveau démarrage remplace le tirage précédent non terminé du même quiz ; un tirage est valide pendant 24 heures. Les tentatives terminées restent inchangées.
- Les clients antérieurs à v0.8 ne voient pas les banques ; actualiser la PWA. Les quiz fixes restent compatibles.

Les banques privées restent dans des fichiers locaux ignorés par Git (par exemple `imports.local/`) avant import via l'interface administrateur.
