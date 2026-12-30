# Feuille de route

1. Prototype local : moteur QCM à choix unique, catalogue de démonstration, correction et tests. Point de validation : démarrage, parcours complet sur navigateur, compilation sans erreur.
2. Installation PWA : manifeste, icônes, service worker et workflow GitHub Pages préparés ; publication et tests sur Android/iOS à valider.
3. Comptes Supabase : projet européen gratuit configuré, migrations et tests RLS exécutés avec succès le 29 décembre 2026 ; comptes de test réels et publication validés ; connexion et révision sur téléphone à confirmer à chaque nouvelle version.
4. Import JSON : validation côté client et serveur, prévisualisation, publication, versionnement ; test SQL exécuté avec succès le 29 décembre 2026 ; v0.4 déployée et parcours d’import via l’interface vérifié avec un quiz SES de 10 questions.
5. Autres questions :
   - 5a. Choix multiples, vrai/faux, réponses numériques : format JSON v2 compatible avec v1 ; 34 tests unitaires et 6 tests PWA réussis ; migration et trois suites SQL validées le 29 décembre 2026 ; historique existant vérifié. Frontend v0.5 déployé (66246c0) et import d’un quiz de physique-chimie de 8 questions mixtes validé dans l’application publiée le 29 décembre 2026 ; correction 7/8 attendue (choix multiple incomplet volontaire), saisies numériques incluant virgule et notation scientifique, borne de tolérance et historique vérifiés.
   - 5b.1. LaTeX (v0.6) : rendu KaTeX local dans le catalogue, les questions, les réponses, les aperçus et les corrections ; validation des formules à l’import, 40 tests unitaires et 7 tests PWA réussis, essai sur viewport 390 × 844 et résultat local 4/4 validés le 30 décembre 2026. Aucune migration Supabase. Déploiement frontend et import dans l’application publiée à vérifier.
   - 5b.2. Illustrations et schémas : à réaliser ensuite.
6. Historique, statistiques par compétence et révisions ciblées.
7. Rôles enseignants, groupes, attributions, résultats de groupe.

Valider chaque étape avant de poursuivre. Ne pas publier de vrais quiz, de clés secrètes ni de données personnelles dans le dépôt. Le projet reste gratuit au départ, sous réserve des limites des offres d'hébergement/authentification.
