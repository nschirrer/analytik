# Store People Overview — application macOS

## Pourquoi cette app

Je travaille dans l'équipe de management de l'Apple Store R394 (marché Paris 2). Les informations sur l'équipe du magasin sont aujourd'hui dispersées dans des exports CSV des outils RH. Je les analyse à la main ou avec des scripts Python ponctuels, ce qui prend du temps et ne donne jamais une vue d'ensemble.

Je veux une app macOS native, **Store People Overview**, qui me donne en un coup d'œil l'état de l'équipe : qui en fait partie, dans quel rôle et avec quel contrat, qui est absent quand, et si la règle de prévenance des congés est respectée. Je l'utiliserai seul, sur mon Mac, pour préparer mes points d'équipe et mes décisions de planning.

Tu pars d'un dépôt vide. Tu es le propriétaire et le mainteneur à long terme de ce code : sa conception t'appartient.

## Ce que la v1 doit permettre

1. **Importer** un ou plusieurs exports « Total Request History » (glisser-déposer ou Fichier > Importer…), avec un aperçu avant validation (nombre de lignes, période couverte, anomalies). Les imports se cumulent dans un historique local, sans doublon, et un journal garde la trace de chaque import.
2. **Voir l'équipe** : liste triable et filtrable des membres de l'équipe (groupe de métiers, poste, temps plein / partiel), recherche, et une fiche par personne avec l'historique de ses demandes d'absence.
3. **Voir les absences** : qui est absent aujourd'hui, cette semaine, et sur les quatre prochaines semaines, filtrable par groupe de métiers.
4. **Suivre la règle des 31 jours** par trimestre fiscal : les indicateurs décrits plus bas, avec comparaison au trimestre précédent.
5. **Exporter** la liste affichée (après filtres) en CSV.

Limite connue : l'export ne contient que les personnes qui ont fait au moins une demande d'absence. La v1 s'en contente, mais l'architecture doit permettre d'ajouter d'autres sources plus tard (liste d'effectif, plannings, formations) sans réécrire l'existant.

## Les données d'entrée

Export « Total Request History » :
- Fichier CSV encodé en UTF-16, séparé par des tabulations, une ligne par **jour** d'absence. Accepte aussi l'UTF-8 (avec ou sans BOM).
- Colonnes utilisées : `Team Member Name`, `Request Date`, `Request Type`, `Date(s)`, `Days from Request to Target`, `Job Group`, `Job Title`, `FT / PT`, `Form ID`, `Store ID`, `Time Away Request Status`. Les autres colonnes sont ignorées. Une colonne manquante ou une valeur illisible produit un message clair, jamais un crash.
- Dates au format `MM/DD/YY`.
- `Request Type` : `Refresh/Renew` = congés payés, `Other` = autre. `Time Away Request Status` : `APPROVED` / `DENIED` / `CANCELED` = approuvée / refusée / annulée. Une valeur inconnue est conservée telle quelle et signalée à l'import.
- `Form ID` identifie un jour, pas une demande. Il sert à dédoublonner : quand le même `Form ID` revient dans un import plus récent, la version la plus récente l'emporte.

## Règles métier

Ces règles ont été validées avec moi. Mon script Python actuel (en annexe) sert de référence pour les tests : le regroupement en demandes, les trimestres et les catégories de délai doivent donner exactement les mêmes résultats que lui.

- **On compte en demandes, pas en jours.** Trois semaines de congés posées en une fois = une demande. L'export n'ayant pas d'identifiant de demande, une demande regroupe les jours d'une même personne qui ont la même date de demande, le même type et le même statut, et qui se suivent avec un écart de 3 jours au plus. Le délai d'une demande est celui de son premier jour ; son mois et son trimestre sont ceux de son premier jour. Le nombre de jours est donné en complément, jamais comme indicateur principal.
- **Règle des 31 jours** : les congés payés doivent être demandés au moins 31 jours avant. Un délai négatif est une saisie après coup (régularisation) ; de 0 à 30 jours, une planification tardive ; 31 jours et plus, conforme. L'indicateur de la règle est le taux de demandes de congés payés approuvées à moins de 31 jours. Le taux global (congés payés + autre) est affiché à part, jamais à la place.
- **Indicateurs de prévenance par trimestre** : taux global, taux congés payés, taux « autre » ; parmi les demandes à moins de 31 jours, part saisie après coup et part planifiée tardivement ; délai médian ; les 5 personnes qui concentrent le plus de demandes tardives et leur part cumulée ; taux par groupe de métiers, en signalant quand un taux ne repose que sur une personne ; liste des exceptions congés payés, demande par demande ; demandes refusées.
- **Trimestres fiscaux Apple** : l'exercice se termine le dernier samedi de septembre et commence le lendemain (dimanche). Le premier trimestre compte 13 semaines, ou 14 si l'exercice en compte 53 ; les suivants comptent 13 semaines. Exemples à couvrir par des tests : Q1 FY27 commence le dimanche 27/09/2026 ; FY28 compte 53 semaines (du 26/09/2027 au 30/09/2028).
- **Aucun motif médical** : le type « autre » ne précise pas le motif. L'app ne doit jamais en déduire ni en suggérer un.

## Contraintes techniques

- Swift 6 avec la concurrence stricte, SwiftUI, Swift Charts, persistance locale (SwiftData sauf raison contraire que tu m'expliques). macOS 26 minimum, Apple Silicon.
- La logique métier (lecture des exports, regroupement en demandes, trimestres, indicateurs) vit dans un package Swift local sans dépendance à SwiftUI, testé avec Swift Testing. L'app ne fait qu'afficher et orchestrer.
- Aucune dépendance tierce dans l'app. Aucun accès réseau : pas d'entitlement réseau, pas de télémétrie. App sandboxée.
- Le projet se construit et se teste en ligne de commande (`xcodebuild`, `swift test`). Les commandes exactes figurent dans le README.
- Signature « Sign to Run Locally » : pas de notarisation ni de distribution en v1.

## Données personnelles — non négociable

Les exports contiennent des données nominatives de salariés, soumises au RGPD.
- Aucun export réel n'entre dans le dépôt. Le `.gitignore` exclut les CSV et TSV hors du dossier de fixtures, et tu vérifies le contenu de chaque commit.
- Tests, fixtures et aperçus SwiftUI utilisent uniquement des données synthétiques (noms fictifs) que tu génères au format exact de l'export réel (UTF-16, tabulations, `MM/DD/YY`).
- Aucun nom de personne dans les logs.
- Un réglage « Effacer toutes les données » supprime l'historique local.

## Interface et rédaction

- Une vraie app Mac : barre latérale, barre d'outils, tableaux natifs, inspecteur, menus et raccourcis standard (⌘O pour importer, ⌘F pour chercher), mode sombre, libellés VoiceOver, y compris sur les graphiques. Suis les Human Interface Guidelines de macOS.
- Interface en français, gérée par un String Catalog pour pouvoir ajouter l'anglais plus tard.
- Règles rédactionnelles de l'interface : vouvoiement, ton sobre, sans superlatif ni point d'exclamation ; majuscule au premier mot seulement dans les titres ; majuscules accentuées (« État », « Équipe ») ; espace insécable avant `:` `;` `?` `!` et dans les guillemets « » ; dates au format JJ/MM/AAAA, heures sur 24 h, virgule décimale, « 12,5 % ». Utilise les formatters Foundation avec la locale `fr_FR` plutôt que des chaînes construites à la main.
- Écriture inclusive : formulations épicènes (« membre de l'équipe », « personne »), jamais de point médian. Les classements de personnes ou de groupes se font par ordre alphabétique ou par volume.
- Pas de logo Apple dans l'app.

## Façon de travailler

- Commence par lire ce brief en entier, puis pose-moi en une fois les questions dont la réponse change vraiment la conception (cinq au maximum). Propose ensuite un plan en quelques étapes, chacune se terminant par quelque chose que je peux lancer et voir. Attends mon accord sur ce plan avant d'écrire le code. Ensuite, avance d'étape en étape sans me redemander la permission pour ce qui découle du plan validé.
- Commence par le cœur métier et ses tests : c'est là que se jouent la justesse des chiffres. Vérifie l'équivalence avec le script Python de référence sur des fixtures synthétiques, cas limites compris (UTF-16 et UTF-8, colonne manquante, date invalide, doublons de `Form ID`, délais négatifs, exercice de 53 semaines, demandes à cheval sur deux trimestres).
- Mets en place tôt une façon de vérifier ton travail (build, tests, captures d'écran de l'app lancée) et utilise-la à chaque étape. À la fin de chaque étape : build et tests au vert, commit avec un message clair.
- Si une règle métier te semble ambiguë, ne devine pas : pose la question, ou isole le choix derrière une constante nommée et documentée, et signale-le.
- Pas de fonctionnalité, d'abstraction ou d'option au-delà de ce que demande le brief. L'extensibilité demandée (autres sources plus tard) se limite à une frontière claire entre lecture des sources et modèle de données.
- Crée un `CLAUDE.md` qui consigne les règles métier, les règles de confidentialité et les commandes de build et de test, pour les sessions suivantes. Tiens-le à jour quand une décision change.

## Finir le travail

Ne t'arrête pas tant qu'il reste du travail que je t'ai demandé. Les obstacles ordinaires (erreur de compilation, test qui échoue, outil qui ne répond pas) se diagnostiquent et se contournent avec les moyens dont tu disposes. Arrête-toi seulement si tu as besoin d'une décision que je suis seul à pouvoir prendre, ou si Xcode ou un outil indispensable manque sur la machine : dans ce cas, dis-le clairement. Avant d'annoncer qu'une chose est faite, vérifie-la avec un résultat d'outil de cette session ; si quelque chose n'est pas vérifié, dis-le.

## Comptes rendus

Je ne vois pas tes appels d'outils. À chaque fin d'étape, écris un compte rendu court qui se suffit à lui-même : d'abord ce qui marche et comment le voir, puis les décisions prises, puis ce qui reste ou ce dont tu as besoin de moi. Phrases complètes, mots simples, pas d'abréviations inventées en cours de route.

## La v1 est terminée quand

- J'importe un export réel et je vois l'effectif, les absences des quatre prochaines semaines et les indicateurs de prévenance du trimestre. Sur les mêmes données, le regroupement en demandes et les trimestres sont identiques à ceux du script Python.
- Le build et tous les tests passent en ligne de commande.
- Aucune donnée réelle n'est présente dans le dépôt ni dans son historique.

---

## Annexe — script Python de référence (`prep_absences.py`)

Ce script produit l'historique enrichi et les taux par trimestre. Il fait foi pour le regroupement en demandes et le calcul des trimestres.

```python
#!/usr/bin/env python3
import sys, datetime as dt
import pandas as pd

SEUIL = 31

def fy_end(year):
    d = dt.date(year, 9, 30)
    while d.weekday() != 5:
        d -= dt.timedelta(days=1)
    return d

def trimestre_fiscal(d):
    d = d.date() if hasattr(d, "date") else d
    fy = d.year + 1 if d > fy_end(d.year) else d.year
    start = fy_end(fy - 1) + dt.timedelta(days=1)
    weeks = (fy_end(fy) - start).days // 7 + 1
    w = (d - start).days // 7
    q1 = 14 if weeks == 53 else 13
    q = 1 if w < q1 else min(4, 2 + (w - q1) // 13)
    return f"Q{q} FY{str(fy)[-2:]}"

def lire_brut(path):
    for enc in ("utf-16", "utf-8-sig", "utf-8"):
        try:
            df = pd.read_csv(path, sep="\t", encoding=enc)
            if df.shape[1] > 5:
                break
        except Exception:
            continue
    df.columns = [c.strip() for c in df.columns]
    return pd.DataFrame({
        "form_id": df["Form ID"].astype(str),
        "nom": df["Team Member Name"].astype(str).str.strip(),
        "groupe": df["Job Group"].astype(str).str.strip(),
        "poste": df["Job Title"].astype(str).str.strip(),
        "contrat": df["FT / PT"].astype(str).str.strip(),
        "type": df["Request Type"].map({"Refresh/Renew": "Congés payés", "Other": "Autre"}).fillna(df["Request Type"]),
        "statut": df["Time Away Request Status"].map({"APPROVED": "Approuvée", "DENIED": "Refusée", "CANCELED": "Annulée"}).fillna(df["Time Away Request Status"]),
        "date_demande": pd.to_datetime(df["Request Date"], format="%m/%d/%y"),
        "date_absence": pd.to_datetime(df["Date(s)"], format="%m/%d/%y"),
        "delai": df["Days from Request to Target"].astype(int),
        "magasin": df["Store ID"].astype(str),
    })

def enrichir(df):
    df = df.sort_values(["nom", "date_demande", "type", "statut", "date_absence"]).reset_index(drop=True)
    blocs, b, prev = [], 0, None
    for r in df.itertuples():
        key = (r.nom, r.date_demande, r.type, r.statut)
        if prev is None or key != prev[0] or (r.date_absence - prev[1]).days > 3:
            b += 1
        blocs.append(b)
        prev = (key, r.date_absence)
    df["bloc"] = blocs
    df["trimestre"] = df["date_absence"].apply(trimestre_fiscal)
    df["mois"] = df["date_absence"].dt.strftime("%Y-%m")
    df["categorie"] = df["delai"].apply(lambda v: "Saisie après coup" if v < 0 else ("Moins de 31 j" if v < SEUIL else "31 j et plus"))
    df["moins31"] = (df["delai"] < SEUIL).astype(int)
    df["date_demande"] = df["date_demande"].dt.strftime("%Y-%m-%d")
    df["date_absence"] = df["date_absence"].dt.strftime("%Y-%m-%d")
    cols = ["trimestre", "mois", "nom", "groupe", "poste", "contrat", "type", "statut",
            "date_demande", "date_absence", "delai", "categorie", "moins31", "bloc", "magasin", "form_id"]
    return df[cols]

def main():
    df = lire_brut(sys.argv[1])
    if len(sys.argv) > 3:
        hist = pd.read_csv(sys.argv[3], dtype={"form_id": str})
        hist = hist[["form_id", "nom", "groupe", "poste", "contrat", "type", "statut", "date_demande", "date_absence", "delai", "magasin"]]
        hist["date_demande"] = pd.to_datetime(hist["date_demande"])
        hist["date_absence"] = pd.to_datetime(hist["date_absence"])
        df = pd.concat([hist, df]).drop_duplicates("form_id", keep="last")
    out = enrichir(df)
    out.to_csv(sys.argv[2], index=False, encoding="utf-8")
    a = out[out.statut == "Approuvée"]
    for t, g in a.groupby("trimestre"):
        cp = g[g.type == "Congés payés"]
        print(f"{t}: {len(g)} jours approuvés, {g.moins31.mean():.1%} < 31 j ; congés payés < 31 j : {cp.moins31.mean():.1%}")

if __name__ == "__main__":
    main()
```

Note sur le script : il calcule le trimestre et le mois jour par jour, et ses taux imprimés sont en jours. Les règles ci-dessus (trimestre et délai de la demande = ceux de son premier jour, indicateurs en demandes) l'emportent : l'équivalence porte sur le regroupement en demandes (`bloc`), sur les trimestres et sur les catégories de délai.
