# Metrixator — notes de version

## 1.0 (décembre 2026) — gel des fonctionnalités

Première version complète. App macOS native (SwiftUI), 100 % locale, en français et en anglais.

### Indispensable (cahier des charges)
- **Tableau de synthèse** : une tuile par résultat, période PWK / L4W / QTD / YTD (⌘1…⌘4), navigation dans les semaines, tableau vide guidé.
- **Ajout d'un résultat** : titre, description, nature (unités, montant, %, score), unité, cumul (somme ou moyenne), sens, couleur, aperçu en direct ; doublons bloqués.
- **Format d'affichage** : chiffre, courbe, barres, Y/Y, N vs N-1, au choix pour chaque résultat.
- **Période mesurée** : semaines fiscales (52/53 semaines, trimestres de 13 semaines), exercice et premier jour de semaine réglables ; Y/Y calculé ou saisi.

### Souhaitable (cahier des charges)
- **Vue détaillée** : quatre périodes, graphique de 13 semaines à tout l'historique, historique modifiable.
- **Import / export CSV**, avec rapport des doublons et des lignes incorrectes.

### Ajouté ensuite
- **Saisie de la semaine** pour tous les résultats d'un coup (⌘E).
- **Mes tableaux** : tableaux personnalisés dans la barre latérale ; un résultat peut figurer dans plusieurs tableaux (⇧⌘N).
- **Fichier CSV source** : un CSV local complété chaque semaine sert de base de données ; bouton Actualiser (⌘R) et actualisation au lancement ; valeurs différentes signalées et remplacées seulement sur demande ; encodages Excel Windows et Mac.
- **Mes vues superposées** : 2 à 6 résultats en base 100 sur un même graphique (courbes, barres groupées, barres + courbes, aires empilées), corrélation de chaque paire, valeurs réelles (⌥⌘N).
- **Barre d'outils** : période centrée en bleu, semaine de référence en orange quand elle n'est pas la dernière, groupes séparés.
- **Réglages en onglets** : Général, Calendrier, Source CSV, Données.
- **Aide intégrée** (⌘?) : 15 sujets, recherche, ton léger.

### Cas particuliers gérés
- Liste vide affichée telle quelle sur le tableau ; saisie incorrecte signalée par un symbole d'alerte ; doublons bloqués ; suppressions et actualisations annulables (bannière « Annuler », ⌥⌘Z, 30 niveaux).
- Données confidentielles : un seul fichier local en droits 600, aucune connexion réseau, aucun cloud.

### Vérification
- 66 tests automatiques (calculs, calendrier, stockage, CSV, tableaux, vues superposées), compilation et captures d'écran sur macOS 15 et avec Xcode 26 à chaque envoi.

### Pistes pour une version 2
- Distribution signée (projet Xcode, Developer ID, notarisation) pour installer l'app sur d'autres Mac sans alerte Gatekeeper.
- Colonne `tableau` dans le CSV source pour ranger automatiquement les nouveaux résultats.
- Bouton « + » unique regroupant Nouveau résultat, Saisir la semaine et Nouveau tableau.
- Réordonner les tuiles par glisser-déposer dans les tableaux.
- Saisie de la semaine limitée aux résultats du tableau affiché.
- Décalage temporel dans les vues superposées (ex. effet des visiteurs sur les ventes une semaine plus tard).
