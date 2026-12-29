# Format JSON des quiz

## Version 1 (prototype local)

Le contrat est formalisé par `content/schema/quiz.schema.json` (JSON Schema Draft 7).
Le catalogue local charge automatiquement les fichiers JSON de `content/examples/` puis les valide avec Ajv et les règles de cohérence du moteur.

| Champ | Signification |
| --- | --- |
| schemaVersion | Version du format d'échange : 1 |
| id | Identifiant stable du quiz, unique dans le catalogue |
| version | Version du contenu ; commencer à 1 |
| title | Titre affiché |
| educationLevel | Libellé du niveau scolaire |
| subject | Libellé de la matière |
| chapter | Libellé du chapitre |
| difficulty | Entier de 1 à 4 |
| description | Description facultative |
| questions | Tableau de 1 à 100 questions |

Question à choix unique (seul type pris en charge dans l'étape 1) :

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

- Les identifiants de question sont uniques dans un quiz.
- Les identifiants de proposition sont uniques dans une question.
- `answer` contient l'identifiant de la bonne proposition, jamais sa position.
- Les identifiants suivent le format en minuscules décrit dans le schéma.
- Les corrections et les énoncés sont du texte, pas du HTML.
- Le quiz vaut un point par question, sans pénalité. Il doit être complet avant correction.
- Les difficultés sont progressives : 1 découverte, 2 application, 3 consolidation, 4 synthèse.

Les libellés de niveaux, matières et chapitres sont libres dans cette version locale ; à l'étape base de données, ils seront associés à des identifiants canoniques.
Seuls les exemples publics sont inclus dans le code source. À terme l'import administrateur lira ces fichiers, les vérifiera côté client et serveur et séparera les énoncés des corrigés protégés.
Les QCM multiples, vrai/faux, réponses numériques, LaTeX et illustrations sont des évolutions prévues ; ils ne sont pas encore acceptés par le schéma.
