# Format JSON des quiz

## Version 1 (import administrateur)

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

Question à choix unique (seul type pris en charge pour le moment) :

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

## Importer dans Réviséo

1. Connecte-toi avec le compte administrateur et ouvre **Importer un quiz**.
2. Sélectionne un fichier `.json` (1 Mio au maximum) ou colle le contenu. Un fichier = un quiz.
3. Vérifie le résumé et les questions, puis clique sur **Publier le quiz**. Le serveur valide à nouveau toutes les données et le quiz devient disponible pour tous les comptes connectés.
4. Pour une nouvelle version, garde le même `id`, le même niveau, la même matière et le même chapitre ; augmente `version` exactement de 1. La version précédente et ses résultats sont conservés. Une tentative non terminée sur l’ancienne version devra être recommencée.

Les libellés de niveau, matière et chapitre sont libres ; leur casse et leurs espaces périphériques sont ignorés pour la correspondance avec les libellés existants. Un nouveau libellé crée une entrée dans la taxonomie. Utiliser les mêmes libellés (accents inclus) pour regrouper les quiz. Pour une nouvelle matière ou un nouveau chapitre, ne modifier ni le code ni la base manuellement. Un même identifiant de quiz ne peut pas être déplacé de chapitre par import.

Chaque champ de texte est limité à 4 000 caractères, chaque question à 2–8 choix et à 1–20 compétences distinctes. Les identifiants utilisent 1–80 caractères minuscules sans espaces (lettres ASCII, chiffres, tirets et underscores). Aucun champ supplémentaire n’est accepté. La taille du JSON transmis (sous la représentation de PostgreSQL) doit aussi rester sous 1 Mio.

Seuls les exemples publics sont inclus dans le code source. Les quiz privés doivent rester hors du dépôt et être importés directement depuis l’application. Les QCM multiples, vrai/faux, réponses numériques, LaTeX et illustrations sont des évolutions prévues ; ils ne sont pas encore acceptés par le schéma.
