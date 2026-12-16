# Store People Overview — application macOS

## Pourquoi cette app

L'app **Store People Overview** est destinée avant tout au Store Leader d'un Apple Store. Elle sert à voir l'effectif du magasin d'un coup d'œil et à guider les décisions de recrutement et de développement des personnes de l'équipe.

On l'ouvre dans trois situations :
- quand un poste s'ouvre, pour savoir qui est prêt à le prendre ;
- à la fin d'un trimestre, pour faire le point ;
- à tout moment de l'année, pour revoir la situation globale du magasin.

Aujourd'hui, ces informations sont dispersées entre un export RH (le « Current Roster ») et des notes personnelles. L'app les réunit, les complète et les rend lisibles en quelques graphiques.

Tu pars d'un dépôt vide. Tu es le propriétaire et le mainteneur à long terme de ce code : sa conception t'appartient.

## Ce que l'app doit permettre

1. **Une vue globale du magasin**, à l'ouverture de l'app : l'effectif en place, avec ses grandes répartitions (femmes / hommes, temps plein / temps partiel, par expérience, par poste).
2. **Une fiche par collaborateur**, consultable et modifiable (détail plus bas), avec l'historique de ses modifications.
3. **Une vue par expérience et une vue par poste** : qui en fait partie, avec les mêmes répartitions.
4. **Des rapports graphiques** sur la répartition femmes / hommes (globale, par expérience, par poste) et sur la répartition temps plein / temps partiel. Chaque rapport s'exporte en image PNG.
5. **Une vue du pipeline de talents, poste par poste** : le plan de succession du poste (personnes en place, personnes qui le visent avec leur niveau de préparation) et sa répartition femmes / hommes.
6. **Un filtre sur le statut** (Active / Leave), disponible sur les vues et les rapports. Il permet de voir l'effectif réellement présent, sans les absences de longue durée.

## Les données d'entrée : le fichier « Current Roster »

Je te fournis un vrai fichier « Current Roster » en même temps que ce prompt. Sers-t'en pour comprendre le format et pour vérifier que l'import fonctionne. C'est le seul fichier que l'app importe.

Format :
- CSV en UTF-16 little-endian, colonnes séparées par des tabulations, une ligne par collaborateur.
- Colonnes : `Department`, `Std Job Title`, `Preferred Full Name`, `Email Address`, `Employee Position Id`, `Adjusted Retail Status`, `Termination Date`, puis une dernière colonne **sans titre** qui contient le Full Time Equivalent (FTE).
- Le FTE utilise la virgule comme séparateur décimal (`1,0`, `0,8`, `0,2`…). **1,0 = temps plein, toute valeur inférieure = temps partiel.**
- `Preferred Full Name` est au format `NOM, Prénom`, avec une casse variable. Certains noms sont incomplets : l'import doit les accepter tels quels, sans planter.
- `Adjusted Retail Status` vaut `Active` ou `Leave`. `Leave` correspond à une absence de longue durée.
- `Department` correspond à l'**expérience** du collaborateur (Backstage, Genius Bar, Selling…).
- `Std Job Title` correspond au **poste**.

Comment l'import se comporte :
- Un collaborateur est identifié par son `Employee Position Id`. Cet identifiant figure sur sa fiche.
- Un nouvel import met à jour les fiches existantes **sans jamais effacer les données saisies dans l'app** (genre, plan de développement, postes visés, notes…).
- Si une valeur du fichier diffère d'une valeur modifiée dans l'app (par exemple une personne changée d'expérience à la main), l'aperçu de l'import montre la différence et me laisse choisir laquelle garder.
- Une personne absente du nouvel import, ou qui a une `Termination Date`, est **archivée** : sa fiche est conservée et consultable, mais elle ne compte plus dans l'effectif.
- Avant de valider un import, j'en vois un aperçu : nouvelles personnes, fiches modifiées, personnes archivées, lignes illisibles.

## La fiche collaborateur

Champs venant du fichier (modifiables dans l'app) :
- nom, adresse e-mail, Employee Position Id ;
- expérience, poste ;
- FTE et type de contrat qui en découle (temps plein / temps partiel) ;
- statut (Active / Leave).

Champs saisis dans l'app :
- **genre** : Homme ou Femme. Tant qu'il n'est pas saisi, la fiche est signalée comme incomplète et la personne compte dans les rapports comme « non renseigné » ;
- **état du plan de développement** : vide, en construction ou complet ;
- **postes visés** : un ou plusieurs postes, chacun avec son **niveau de préparation** : « Prêt maintenant », « Prêt dans 6 à 12 mois » ou « Prêt dans 12 à 24 mois » ;
- **notes** : un champ de texte libre.

Chaque fiche garde un **journal des modifications** : date, champ modifié, ancienne et nouvelle valeur, et origine (saisie dans l'app ou import).

Je dois pouvoir repérer facilement les fiches incomplètes (genre ou plan de développement non renseigné), pour les compléter après le premier import.

## Les référentiels modifiables

- **Expériences** : je peux renommer une expérience et changer un collaborateur d'expérience. Une expérience renommée doit rester reliée au nom qu'elle porte dans le fichier, pour que les imports suivants la retrouvent.
- **Postes** : la liste vient du fichier. Je peux renommer un poste et en ajouter (par exemple un poste visé que personne n'occupe encore). La même règle de correspondance avec le fichier s'applique.

## Sauvegarde et confidentialité

- Les données restent **uniquement en local** sur le Mac : aucun accès réseau, aucune télémétrie, aucune synchronisation.
- L'app exporte toute sa base dans **un seul fichier de sauvegarde, chiffré par un mot de passe**, et sait la réimporter. Utilise un chiffrement standard et robuste (dérivation de clé à partir du mot de passe, puis chiffrement authentifié). Un mauvais mot de passe ou un fichier abîmé produit un message clair, sans rien écraser.
- Le statut `Leave` correspond à une absence pour raison de santé. L'app affiche les statuts sous leurs libellés d'origine, « Active » et « Leave », en français comme en anglais, et ne mentionne jamais de motif.
- Le dépôt ne doit contenir **aucune donnée réelle**. Le fichier que je te fournis reste hors du dépôt, ou dans un dossier exclu par le `.gitignore`. Les tests, les fixtures et les aperçus SwiftUI utilisent uniquement des données fictives que tu génères au même format exact (UTF-16, tabulations, colonne FTE sans titre). Vérifie le contenu de chaque commit.

## Interface

- Suis les dernières Human Interface Guidelines d'Apple pour macOS, avec le langage visuel actuel du système. L'app doit avoir l'air d'une app Apple récente, pas d'une page web.
- Référence de style que j'apprécie : **Things 3** (Cultured Code). Ce qui compte, c'est son esprit : une interface sobre et aérée, beaucoup d'espace blanc, une typographie soignée, des animations discrètes, un usage parcimonieux de la couleur, une navigation au clavier rapide. Inspire-t'en sans copier son apparence.
- Une vraie app Mac : barre latérale, barre d'outils, menus et raccourcis standard, recherche, mode sombre, accessibilité VoiceOver (graphiques compris).
- Langues : **français et anglais**, avec un String Catalog. L'app suit la langue du système.
- Rédaction en français : vouvoiement, ton sobre ; majuscule au premier mot seulement dans les titres ; majuscules accentuées (« État », « Équipe ») ; espace insécable avant `:` `;` `?` `!` et guillemets « » ; virgule décimale et « 12,5 % ». Utilise les formatters Foundation selon la langue plutôt que des chaînes construites à la main.
- Écriture inclusive : formulations épicènes quand c'est possible (« membre de l'équipe », « personne »), jamais de point médian. Les classements se font par ordre alphabétique ou par volume.
- Pas de logo Apple dans l'app.

## Contraintes techniques

- Mon Mac : macOS 27.3, Xcode installé et à jour. Je peux lancer des apps non signées. Cible macOS 27 au minimum.
- Swift 6 avec la concurrence stricte, SwiftUI, Swift Charts, persistance locale (SwiftData sauf raison contraire que tu m'expliques).
- La logique (lecture du fichier, rapprochement à l'import, calculs des répartitions, sauvegarde chiffrée) vit dans un package Swift local, sans dépendance à SwiftUI, testé avec Swift Testing. L'app affiche et orchestre.
- Aucune dépendance tierce. App sandboxée, sans entitlement réseau.
- Le projet se construit et se teste en ligne de commande (`xcodebuild`, `swift test`). Les commandes exactes figurent dans le README.
- Le code vit dans un nouveau dépôt Git dédié à l'app.

## Façon de travailler

- Tu avances seul, de bout en bout, sans attendre de validation entre les étapes. Commence par lire ce brief et le fichier fourni, puis découpe le travail en étapes qui se terminent chacune par quelque chose que je peux lancer et voir.
- Si une décision que je suis seul à pouvoir prendre te bloque, pose la question. Pour le reste, choisis, avance, et signale ton choix dans le compte rendu.
- Commence par le cœur : l'import du fichier et ses tests (encodage UTF-16, FTE à virgule, colonne sans titre, noms incomplets, réimport qui préserve les saisies, conflits entre le fichier et l'app, archivage). Puis la sauvegarde chiffrée et ses tests (aller-retour complet, mauvais mot de passe, fichier abîmé).
- Mets en place tôt une façon de vérifier ton travail (build, tests, captures d'écran de l'app lancée avec des données fictives) et utilise-la à chaque étape. À la fin de chaque étape : build et tests au vert, puis un commit avec un message clair.
- Pas de fonctionnalité, d'abstraction ou d'option au-delà de ce que demande ce brief.
- Crée un `CLAUDE.md` qui consigne les règles métier, les règles de confidentialité et les commandes de build et de test, pour les sessions suivantes. Tiens-le à jour quand une décision change.

## Finir le travail

Ne t'arrête pas tant qu'il reste du travail que je t'ai demandé. Les obstacles ordinaires (erreur de compilation, test qui échoue, outil qui ne répond pas) se diagnostiquent et se contournent avec les moyens dont tu disposes. Arrête-toi seulement si tu as besoin d'une décision que je suis seul à pouvoir prendre. Avant d'annoncer qu'une chose est faite, vérifie-la avec un résultat d'outil de cette session ; si quelque chose n'est pas vérifié, dis-le.

## Comptes rendus

À la fin de chaque étape, écris un compte rendu court. Je ne vois pas tes appels d'outils : il doit se suffire à lui-même. Commence par ce qui marche et comment le voir, puis les choix que tu as faits, puis ce qui reste. Phrases complètes, mots simples, pas d'abréviations inventées en cours de route.

## L'app est terminée quand

- J'importe le fichier « Current Roster » fourni et je retrouve les 96 personnes avec leur expérience, leur poste, leur FTE et leur statut.
- Je complète une fiche (genre, plan de développement, postes visés avec niveau de préparation, notes) et son journal enregistre chaque modification.
- Je réimporte le fichier sans perdre aucune saisie.
- Je vois la vue globale, les vues par expérience et par poste, les rapports femmes / hommes et temps plein / temps partiel, et le pipeline de talents par poste, avec le filtre Active / Leave, et j'exporte chaque rapport en PNG.
- Je renomme une expérience, j'ajoute un poste et je change une personne d'expérience.
- J'exporte la base dans un fichier protégé par mot de passe et je la restaure.
- L'interface fonctionne en français et en anglais.
- Le build et tous les tests passent en ligne de commande, et le dépôt ne contient aucune donnée réelle.
