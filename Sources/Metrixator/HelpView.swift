#if os(macOS)
import MetrixatorCore
import SwiftUI

/// Fenêtre d'aide (menu Aide, ⌘?) : une liste de sujets, une recherche, et un ton qui ne se prend pas trop au sérieux.
struct HelpView: View {
    @Environment(MetricStore.self) private var store
    @AppStorage("helpTopic") private var selection: String = HelpTopic.ID.welcome.rawValue
    @State private var search = ""

    var body: some View {
        let topics = HelpTopic.all
        let filtered = search.isEmpty ? topics : topics.filter { $0.matches(search) }
        NavigationSplitView {
            List(selection: Binding(get: { selection }, set: { if let s = $0 { selection = s } })) {
                ForEach(HelpTopic.Group.allCases, id: \.self) { group in
                    let items = filtered.filter { $0.group == group }
                    if !items.isEmpty {
                        Section(group.title) {
                            ForEach(items) { topic in
                                Label(topic.title, systemImage: topic.icon).tag(topic.id.rawValue)
                            }
                        }
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 300)
            .overlay {
                if filtered.isEmpty {
                    ContentUnavailableView.search(text: search)
                }
            }
        } detail: {
            if let topic = topics.first(where: { $0.id.rawValue == selection }) {
                HelpTopicView(topic: topic) { selection = $0.rawValue }
                    .id(topic.id)
            }
        }
        .searchable(text: $search, placement: .sidebar, prompt: Text(tr("Rechercher dans l'aide", "Search help")))
        .frame(minWidth: 760, minHeight: 520)
        .id(store.settings.language)
    }
}

struct HelpTopicView: View {
    let topic: HelpTopic
    let open: (HelpTopic.ID) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Image(systemName: topic.icon)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.accentColor.gradient))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(topic.title).font(.title.weight(.semibold))
                        Text(topic.summary).font(.title3).foregroundStyle(.secondary)
                    }
                }
                .padding(.bottom, 4)
                ForEach(Array(topic.blocks.enumerated()), id: \.offset) { _, block in
                    HelpBlockView(block: block, open: open)
                }
            }
            .padding(28)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(topic.title)
    }
}

struct HelpBlockView: View {
    let block: HelpBlock
    let open: (HelpTopic.ID) -> Void

    var body: some View {
        switch block {
        case .heading(let text):
            Text(text).font(.title3.weight(.semibold)).padding(.top, 6)
        case .text(let text):
            Text(markdown(text)).fixedSize(horizontal: false, vertical: true).lineSpacing(3)
        case .steps(let steps):
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(i + 1)")
                            .font(.callout.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(Color.accentColor))
                            .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
                        Text(markdown(step)).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        case .bullets(let items):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("•").foregroundStyle(.secondary)
                        Text(markdown(item)).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        case .tip(let text):
            callout(text, icon: "lightbulb.fill", color: .yellow)
        case .warning(let text):
            callout(text, icon: "exclamationmark.triangle.fill", color: Theme.warning)
        case .shortcuts(let rows):
            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 8) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    GridRow {
                        Text(row.keys)
                            .font(.system(.callout, design: .rounded).weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.07)))
                            .gridColumnAlignment(.trailing)
                        Text(row.action)
                    }
                }
            }
        case .related(let ids):
            HStack(spacing: 8) {
                Text(tr("Voir aussi :", "See also:")).foregroundStyle(.secondary)
                ForEach(ids, id: \.self) { id in
                    if let topic = HelpTopic.all.first(where: { $0.id == id }) {
                        Button(topic.title) { open(id) }
                            .buttonStyle(.link)
                    }
                }
            }
            .padding(.top, 8)
        }
    }

    private func callout(_ text: String, icon: String, color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: icon).foregroundStyle(color)
            Text(markdown(text)).fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(color.opacity(0.12)))
    }

    private func markdown(_ s: String) -> AttributedString {
        (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(s)
    }
}

// MARK: - Contenu

enum HelpBlock {
    case heading(String)
    case text(String)
    case steps([String])
    case bullets([String])
    case tip(String)
    case warning(String)
    case shortcuts([(keys: String, action: String)])
    case related([HelpTopic.ID])

    var searchableText: String {
        switch self {
        case .heading(let s), .text(let s), .tip(let s), .warning(let s): return s
        case .steps(let a), .bullets(let a): return a.joined(separator: " ")
        case .shortcuts(let rows): return rows.map { "\($0.keys) \($0.action)" }.joined(separator: " ")
        case .related: return ""
        }
    }
}

struct HelpTopic: Identifiable {
    enum ID: String {
        case welcome, dashboard, addResult, weeklyEntry, displayFormats, detail
        case customDashboards, layeredViews
        case linkedCSV, importExport, fiscalCalendar
        case mistakes, privacy, shortcuts, faq
    }

    enum Group: CaseIterable {
        case start, organise, data, extra

        var title: String {
            switch self {
            case .start: return tr("Bien démarrer", "Getting started")
            case .organise: return tr("Organiser", "Organise")
            case .data: return tr("Données", "Data")
            case .extra: return tr("En cas de besoin", "Just in case")
            }
        }
    }

    let id: ID
    let group: Group
    let icon: String
    let title: String
    let summary: String
    let blocks: [HelpBlock]

    func matches(_ query: String) -> Bool {
        let q = Metric.normalize(query)
        let haystack = Metric.normalize(([title, summary] + blocks.map(\.searchableText)).joined(separator: " "))
        return q.split(separator: " ").allSatisfy { haystack.contains($0) }
    }

    // Recalculé à chaque affichage pour suivre la langue choisie.
    static var all: [HelpTopic] {
        [
            HelpTopic(
                id: .welcome, group: .start, icon: "hand.wave.fill",
                title: tr("Bienvenue", "Welcome"),
                summary: tr("Metrixator en deux minutes chrono (café non compris).", "Metrixator in two minutes flat (coffee not included)."),
                blocks: [
                    .text(tr("Metrixator rassemble vos chiffres de la semaine (chiffre d'affaires, visiteurs, taux de conversion, nombre de cafés bus en réunion…) sur un **tableau de synthèse** clair, et calcule tout seul les cumuls et les progressions. Fini le tableur à 14 onglets dont personne ne se souvient de la formule.",
                             "Metrixator gathers your weekly figures (revenue, visitors, conversion rate, coffees drunk in meetings…) on a clear **dashboard** and works out totals and progressions for you. Goodbye to the 14-tab spreadsheet whose formulas nobody remembers.")),
                    .heading(tr("Le principe", "The idea")),
                    .steps([
                        tr("**Créez les résultats** à suivre : un titre, une nature (montant, unités, %, score) et un format d'affichage.",
                           "**Create the results** to track: a title, a kind (amount, units, %, score) and a display format."),
                        tr("**Chaque lundi, saisissez la semaine écoulée** (⌘E) ou laissez l'app la récupérer dans votre fichier CSV (⌘R).",
                           "**Every Monday, enter last week** (⌘E) or let the app fetch it from your CSV file (⌘R)."),
                        tr("**Lisez le tableau de synthèse** : semaine précédente, 4 dernières semaines, trimestre ou exercice à date, avec le Y/Y.",
                           "**Read the dashboard**: previous week, last 4 weeks, quarter or year to date, with Y/Y."),
                        tr("**Rangez** vos résultats dans des tableaux par rayon, et **superposez-les** pour voir qui influence qui.",
                           "**Organise** results into per-department dashboards, and **layer them** to see who influences whom."),
                    ]),
                    .tip(tr("L'app est livrée avec des données fictives pour jouer sans risque. Quand vous êtes prêt, Réglages › Données › « Tout effacer… », et place aux vrais chiffres.",
                            "The app comes with made-up data so you can play safely. When you're ready: Settings › Data › “Erase everything…”, and on to the real figures.")),
                    .text(tr("La plus petite unité de temps est la **semaine** : Metrixator ne connaît pas les jours. C'est reposant.",
                             "The smallest unit of time is the **week**: Metrixator doesn't know about days. It's quite relaxing.")),
                    .related([.dashboard, .addResult, .shortcuts]),
                ]),
            HelpTopic(
                id: .dashboard, group: .start, icon: "square.grid.2x2.fill",
                title: tr("Le tableau de synthèse", "The dashboard"),
                summary: tr("Une tuile par résultat, et toutes les réponses d'un coup d'œil.", "One tile per result, every answer at a glance."),
                blocks: [
                    .text(tr("Chaque tuile montre la valeur du résultat sur la période choisie, sa progression **Y/Y** (par rapport à l'an dernier) et, quand c'est possible, l'évolution par rapport à la période précédente. Vert : bonne nouvelle. Rouge : on en reparle en réunion.",
                             "Each tile shows the result's value for the chosen period, its **Y/Y** change (vs last year) and, when possible, the change vs the previous period. Green: good news. Red: we'll discuss it in the meeting.")),
                    .heading(tr("Choisir la période", "Choosing the period")),
                    .bullets([
                        tr("**PWK** : la semaine précédente, c'est-à-dire la dernière semaine terminée (⌘1).", "**PWK**: previous week, i.e. the last completed week (⌘1)."),
                        tr("**L4W** : les 4 dernières semaines (⌘2).", "**L4W**: the last 4 weeks (⌘2)."),
                        tr("**QTD** : le trimestre fiscal à date (⌘3).", "**QTD**: fiscal quarter to date (⌘3)."),
                        tr("**YTD** : l'exercice fiscal à date (⌘4).", "**YTD**: fiscal year to date (⌘4)."),
                    ]),
                    .heading(tr("Remonter le temps", "Going back in time")),
                    .text(tr("Les flèches ‹ › de la barre d'outils changent la semaine de référence. Quand vous regardez une semaine plus ancienne, son nom passe en **orange** : c'est un rappel amical que vous n'êtes plus dans le présent. Un clic dessus vous y ramène, sans DeLorean.",
                             "The ‹ › arrows in the toolbar change the reference week. When you look at an older week its name turns **orange**: a friendly reminder that you're no longer in the present. One click brings you back, no DeLorean required.")),
                    .heading(tr("Les petits signes à connaître", "Little signs worth knowing")),
                    .bullets([
                        tr("**3/4 sem.** en orange : certaines semaines de la période n'ont pas été saisies, le total est donc partiel.", "**3/4 wks** in orange: some weeks of the period are missing, so the total is partial."),
                        tr("**Crayon orange** : aucune valeur pour cette période. Le résultat attend sa saisie, patiemment.", "**Orange pencil**: no value for this period. The result is waiting for you, patiently."),
                        tr("Cliquez sur une tuile pour ouvrir son **détail** ; clic droit pour changer son format, la ranger dans un tableau ou la masquer.", "Click a tile to open its **details**; right-click to change its format, put it in a dashboard or hide it."),
                    ]),
                    .tip(tr("Le Y/Y est calculé si la même semaine de l'an dernier est dans l'app ; sinon, Metrixator utilise le Y/Y que vous avez saisi à la main. Il ne devine jamais.",
                            "Y/Y is calculated if the same week last year is in the app; otherwise Metrixator uses the Y/Y you typed in. It never guesses.")),
                    .related([.displayFormats, .fiscalCalendar, .detail]),
                ]),
            HelpTopic(
                id: .addResult, group: .start, icon: "plus.circle.fill",
                title: tr("Ajouter un résultat", "Adding a result"),
                summary: tr("Un nouveau chiffre à suivre ? Il lui faut un nom et un peu de caractère.", "A new figure to track? It needs a name and a bit of character."),
                blocks: [
                    .steps([
                        tr("Cliquez sur **+** dans la barre d'outils (ou ⌘N).", "Click **+** in the toolbar (or ⌘N)."),
                        tr("Donnez-lui un **titre**. Deux résultats ne peuvent pas porter le même nom : l'app est stricte, mais juste.", "Give it a **title**. Two results can't share a name: the app is strict but fair."),
                        tr("Choisissez sa **nature** : unités, montant, pourcentage ou score. Les % et scores progressent en **points**, les volumes en **%**.", "Pick its **kind**: units, amount, percentage or score. % and scores change in **points**, volumes in **%**."),
                        tr("Indiquez comment cumuler plusieurs semaines : **somme** (ventes) ou **moyenne** (taux, panier moyen).", "Say how to combine several weeks: **sum** (sales) or **average** (rates, average basket)."),
                        tr("Précisez le **sens** : pour un délai d'attente, une baisse est une bonne nouvelle. Les couleurs suivront.", "Set the **direction**: for a waiting time, going down is good news. Colours will follow."),
                        tr("Choisissez un **format d'affichage**, une couleur, et les **tableaux** où il apparaîtra. L'aperçu à droite se met à jour en direct.", "Choose a **display format**, a colour and the **dashboards** it appears on. The preview on the right updates live."),
                    ]),
                    .tip(tr("Créé depuis un tableau personnalisé, le résultat y est coché d'office. Pas besoin de le ranger deux fois.",
                            "Created from a custom dashboard, the result is ticked for it automatically. No need to file it twice.")),
                    .related([.weeklyEntry, .displayFormats, .customDashboards]),
                ]),
            HelpTopic(
                id: .weeklyEntry, group: .start, icon: "square.and.pencil",
                title: tr("Saisir les valeurs", "Entering values"),
                summary: tr("Le rituel du lundi matin, en version rapide.", "The Monday morning ritual, express edition."),
                blocks: [
                    .heading(tr("Toute la semaine d'un coup", "The whole week at once")),
                    .text(tr("**Saisir la semaine** (⌘E) affiche une ligne par résultat pour la semaine choisie. Tapez les valeurs, passez à la suivante avec Tab, validez. Le tout prend moins de temps que de retrouver le bon fichier Excel.",
                             "**Enter the week** (⌘E) shows one row per result for the chosen week. Type the values, Tab to the next one, confirm. All in less time than finding the right Excel file.")),
                    .heading(tr("Une valeur à la fois", "One value at a time")),
                    .text(tr("Depuis le détail d'un résultat, le formulaire « Ajouter une semaine » permet aussi de saisir un **Y/Y manuel**, utile pour les semaines de l'an dernier qui ne sont pas dans l'app.",
                             "From a result's details, the “Add a week” form also lets you enter a **manual Y/Y**, handy for last year's weeks that aren't in the app.")),
                    .bullets([
                        tr("Les nombres s'écrivent à la française ou à l'anglaise : **12 345,5** et **12,345.5** sont tous les deux compris.", "Numbers can be typed French or English style: **12 345,5** and **12,345.5** both work."),
                        tr("Seules les **semaines terminées** sont acceptées. Saisir jeudi le chiffre de la semaine en cours, c'est de la divination.", "Only **completed weeks** are accepted. Entering this week's figure on Thursday is fortune telling."),
                        tr("Une semaine déjà saisie ne peut pas l'être une deuxième fois : modifiez-la dans l'historique du résultat.", "A week that's already entered can't be entered twice: edit it in the result's history."),
                    ]),
                    .related([.linkedCSV, .mistakes]),
                ]),
            HelpTopic(
                id: .displayFormats, group: .start, icon: "chart.xyaxis.line",
                title: tr("Formats d'affichage", "Display formats"),
                summary: tr("Chiffre, courbe, barres… chaque résultat choisit sa tenue.", "Number, line, bars… each result picks its outfit."),
                blocks: [
                    .bullets([
                        tr("**Chiffre** : la valeur en grand et son Y/Y. Sobre et efficace.", "**Number**: the big value and its Y/Y. Sober and effective."),
                        tr("**Courbe** : la valeur et son évolution semaine après semaine.", "**Line**: the value and how it moved week after week."),
                        tr("**Barres** : la même chose, en plus carré.", "**Bars**: the same, but squarer."),
                        tr("**Y/Y** : la progression en vedette, la valeur en second rôle.", "**Y/Y**: the change takes the lead, the value plays support."),
                        tr("**N vs N-1** : cette année et l'an dernier sur la même courbe, pour les nostalgiques.", "**This year vs last**: both years on the same chart, for the nostalgic."),
                    ]),
                    .text(tr("Pour changer de format : clic droit sur la tuile › **Format d'affichage**, ou dans la fenêtre de modification du résultat.",
                             "To change format: right-click the tile › **Display format**, or in the result's edit window.")),
                    .related([.dashboard, .layeredViews]),
                ]),
            HelpTopic(
                id: .detail, group: .start, icon: "doc.text.magnifyingglass",
                title: tr("La vue détaillée", "The detail view"),
                summary: tr("Tout ce qu'un résultat a sur le cœur.", "Everything a result has on its mind."),
                blocks: [
                    .text(tr("Un clic sur une tuile ouvre son détail : les quatre périodes côte à côte, un graphique (de 13 semaines à tout l'historique) et l'**historique** complet des valeurs, où chaque ligne peut être modifiée ou supprimée.",
                             "Clicking a tile opens its details: the four periods side by side, a chart (from 13 weeks to the full history) and the complete **history** of values, where each row can be edited or deleted.")),
                    .related([.weeklyEntry, .mistakes]),
                ]),
            HelpTopic(
                id: .customDashboards, group: .organise, icon: "rectangle.3.group.fill",
                title: tr("Mes tableaux", "My dashboards"),
                summary: tr("Un tableau par rayon, par équipe, ou par humeur.", "One dashboard per department, per team, or per mood."),
                blocks: [
                    .text(tr("Le tableau de synthèse montre tout. Les **tableaux personnalisés** ne montrent que ce que vous choisissez, par exemple les chiffres du rayon accessoires pour le point avec son responsable.",
                             "The main dashboard shows everything. **Custom dashboards** show only what you choose, for instance the accessories department figures for the meeting with its manager.")),
                    .steps([
                        tr("Dans la barre latérale, **Nouveau tableau…** (⇧⌘N) et donnez-lui un nom.", "In the sidebar, **New dashboard…** (⇧⌘N) and give it a name."),
                        tr("Le bouton **Résultats du tableau** (la liste cochée) permet de choisir ce qu'il affiche.", "The **Dashboard results** button (the checklist) lets you pick what it shows."),
                        tr("Ou, depuis n'importe quelle tuile : clic droit › **Tableaux** › cochez.", "Or, from any tile: right-click › **Dashboards** › tick."),
                    ]),
                    .tip(tr("Un même résultat peut vivre dans plusieurs tableaux à la fois. Le don d'ubiquité, enfin.",
                            "The same result can live on several dashboards at once. Finally, the gift of being in two places at once.")),
                    .bullets([
                        tr("Clic droit sur une tuile d'un tableau : **Déplacer vers le début / la fin** pour changer l'ordre.", "Right-click a tile on a dashboard: **Move earlier / later** to reorder."),
                        tr("Clic droit sur un tableau dans la barre latérale : renommer ou supprimer. Supprimer un tableau ne supprime **aucun** résultat, et c'est annulable.", "Right-click a dashboard in the sidebar: rename or delete. Deleting a dashboard deletes **no** results, and it can be undone."),
                        tr("Glissez les tableaux dans la barre latérale pour les réordonner.", "Drag dashboards in the sidebar to reorder them."),
                    ]),
                    .related([.layeredViews, .addResult]),
                ]),
            HelpTopic(
                id: .layeredViews, group: .organise, icon: "square.3.layers.3d",
                title: tr("Vues superposées", "Layered views"),
                summary: tr("Les visiteurs font-ils vraiment les ventes ? Posez la question aux courbes.", "Do visitors really drive sales? Ask the curves."),
                blocks: [
                    .text(tr("Une vue superposée place **2 à 6 résultats sur le même graphique** pour suivre leur influence les uns sur les autres. Ici, pas de Y/Y ni de progression : seule compte la relation.",
                             "A layered view puts **2 to 6 results on the same chart** so you can follow how they influence one another. No Y/Y or progression here: only the relationship matters.")),
                    .heading(tr("La base 100", "Base 100")),
                    .text(tr("Comparer des euros et des pourcentages, c'est comparer des pommes et des poires. Chaque résultat est donc ramené à **100 pour la première semaine affichée** : à 120, il a pris 20 % ; à 90, il a perdu 10 %. La légende rappelle à quoi correspond 100, et le survol du graphique affiche les vraies valeurs.",
                             "Comparing euros and percentages is comparing apples and oranges. So each result is rescaled to **100 for the first week shown**: at 120 it gained 20 %, at 90 it lost 10 %. The legend tells you what 100 stands for, and hovering the chart shows the real values.")),
                    .heading(tr("Les types de superposition", "Layering types")),
                    .bullets([
                        tr("**Courbes superposées** : le classique, une courbe par résultat.", "**Overlaid lines**: the classic, one line per result."),
                        tr("**Barres groupées** : une barre par résultat et par semaine, au-dessus ou en dessous de 100.", "**Grouped bars**: one bar per result and week, above or below 100."),
                        tr("**Barres + courbes** : le premier résultat en barres (un volume), les autres en courbes (un taux). Le bouton « 1er » choisit qui porte les barres.", "**Bars + lines**: the first result as bars (a volume), the others as lines (a rate). The “1st” button picks who gets the bars."),
                        tr("**Aires empilées** : en valeurs réelles si tout le monde a la même unité, sinon en indices.", "**Stacked areas**: in real values if everyone shares the same unit, otherwise as indexes."),
                    ]),
                    .heading(tr("La corrélation", "Correlation")),
                    .text(tr("Pour chaque paire, Metrixator calcule un score de **−1 à +1** : proche de +1, les deux résultats montent et baissent ensemble ; proche de −1, l'un monte quand l'autre baisse ; autour de 0, chacun vit sa vie.",
                             "For each pair, Metrixator works out a score from **−1 to +1**: close to +1, both results rise and fall together; close to −1, one rises when the other falls; around 0, each does its own thing.")),
                    .warning(tr("Corrélation n'est pas causalité. Les ventes de glaces et les coups de soleil montent ensemble en été, mais les glaces ne donnent pas de coups de soleil.",
                                "Correlation isn't causation. Ice-cream sales and sunburns rise together in summer, but ice cream doesn't cause sunburn.")),
                    .text(tr("Les semaines affichées suivent la période de la barre d'outils. En **PWK**, une seule semaine ne raconte pas grand-chose : la vue montre alors les **13 dernières semaines**.",
                             "The weeks shown follow the toolbar period. In **PWK**, a single week doesn't say much, so the view shows the **last 13 weeks**.")),
                    .related([.customDashboards, .displayFormats]),
                ]),
            HelpTopic(
                id: .linkedCSV, group: .data, icon: "arrow.triangle.2.circlepath.doc.on.clipboard",
                title: tr("Fichier CSV source", "Source CSV file"),
                summary: tr("Votre fichier fait la saisie, Metrixator fait le reste.", "Your file does the typing, Metrixator does the rest."),
                blocks: [
                    .text(tr("Si vos chiffres arrivent déjà dans un fichier CSV complété chaque semaine, inutile de les retaper : reliez ce fichier à l'app, elle viendra y chercher les nouveautés.",
                             "If your figures already land in a CSV file that grows every week, no need to type them again: link the file to the app and it will fetch what's new.")),
                    .steps([
                        tr("Réglages (⌘,) › **Source CSV** › **Choisir un fichier CSV…**", "Settings (⌘,) › **CSV source** › **Choose a CSV file…**"),
                        tr("Pas encore de fichier ? **Créer à partir des données actuelles…** écrit un fichier au bon format avec tout l'historique.", "No file yet? **Create from current data…** writes a correctly formatted file with your whole history."),
                        tr("Chaque semaine, ajoutez les nouvelles lignes au fichier, puis cliquez sur **Actualiser** (↻) ou ⌘R.", "Each week, add the new rows to the file, then click **Refresh** (↻) or ⌘R."),
                    ]),
                    .bullets([
                        tr("Seules les **nouvelles valeurs** sont ajoutées ; les nouveaux résultats sont créés automatiquement.", "Only **new values** are added; new results are created automatically."),
                        tr("Si le fichier contient une valeur **différente** de celle de l'app, rien n'est écrasé en douce : l'app vous le signale et propose de remplacer.", "If the file holds a **different** value from the app's, nothing is overwritten behind your back: the app tells you and offers to replace it."),
                        tr("L'actualisation se fait aussi à l'ouverture de l'app (désactivable), et chaque actualisation est **annulable**.", "Refresh also happens when the app opens (can be turned off), and every refresh can be **undone**."),
                        tr("Metrixator ne modifie **jamais** votre fichier. Il le lit, poliment.", "Metrixator **never** modifies your file. It just reads it, politely."),
                    ]),
                    .related([.importExport]),
                ]),
            HelpTopic(
                id: .importExport, group: .data, icon: "tablecells",
                title: tr("Import et export CSV", "CSV import and export"),
                summary: tr("Pour faire ami-ami avec Excel.", "For getting along with Excel."),
                blocks: [
                    .text(tr("**Exporter** (⇧⌘E) écrit toutes les valeurs dans un fichier CSV lisible par Excel, accents compris. **Importer** (⇧⌘I) fait l'inverse, une fois.",
                             "**Export** (⇧⌘E) writes every value to a CSV file Excel can read, accents included. **Import** (⇧⌘I) does the reverse, once.")),
                    .heading(tr("Le format attendu", "Expected format")),
                    .text(tr("Une ligne par résultat et par semaine, séparateur `;` (ou `,`). Colonnes obligatoires : `resultat`, `semaine` (n'importe quel jour de la semaine, au format AAAA-MM-JJ) et `valeur`. En option : `yoy_saisi`, `nature`, `unite`, `agregation`.",
                             "One row per result and week, separated by `;` (or `,`). Required columns: `resultat`, `semaine` (any day of the week, as YYYY-MM-DD) and `valeur`. Optional: `yoy_saisi`, `nature`, `unite`, `agregation`.")),
                    .text("`resultat;semaine;valeur`\n`Visiteurs;2026-11-30;25175`\n`Chiffre d'affaires;2026-11-30;538100`"),
                    .tip(tr("Les lignes en double sont ignorées, les lignes incorrectes sont listées avec leur numéro. Personne n'est puni.",
                            "Duplicate rows are skipped, incorrect rows are listed with their line number. Nobody gets punished.")),
                    .related([.linkedCSV]),
                ]),
            HelpTopic(
                id: .fiscalCalendar, group: .data, icon: "calendar",
                title: tr("Calendrier fiscal", "Fiscal calendar"),
                summary: tr("Des semaines bien rangées, des trimestres de 13 semaines.", "Neat weeks, 13-week quarters."),
                blocks: [
                    .text(tr("Par défaut, l'exercice se termine le **dernier samedi de septembre** et les semaines vont du dimanche au samedi. Chaque trimestre compte 13 semaines ; certaines années en ont 53, et la 53e rejoint le T4, qui fait un peu de rab.",
                             "By default the fiscal year ends on the **last Saturday of September** and weeks run Sunday to Saturday. Each quarter has 13 weeks; some years have 53, and the 53rd joins Q4, which gets a bit of overtime.")),
                    .text(tr("Tout se règle dans Réglages › **Calendrier** : mois de fin d'exercice et premier jour de la semaine. Les valeurs déjà saisies sont recalées automatiquement.",
                             "Everything is in Settings › **Calendar**: fiscal year end month and first day of the week. Values already entered are realigned automatically.")),
                    .text(tr("Les semaines se notent **S10 FY27** : 10e semaine de l'exercice 2027.", "Weeks are written **W10 FY27**: 10th week of fiscal year 2027.")),
                ]),
            HelpTopic(
                id: .mistakes, group: .extra, icon: "arrow.uturn.backward.circle.fill",
                title: tr("Erreurs et annulation", "Mistakes and undo"),
                summary: tr("Tout le monde se trompe. Metrixator pardonne.", "Everyone makes mistakes. Metrixator forgives."),
                blocks: [
                    .bullets([
                        tr("Une saisie incorrecte affiche un **symbole d'alerte** à côté du champ, avec l'explication. Rien n'est enregistré tant que ce n'est pas corrigé.", "Incorrect input shows an **alert symbol** next to the field, with an explanation. Nothing is saved until it's fixed."),
                        tr("Une valeur déjà saisie pour la même semaine est **bloquée**, avec un message pour vous diriger vers l'historique.", "A value already entered for the same week is **blocked**, with a message pointing you to the history."),
                        tr("Après une suppression (résultat, valeur, tableau, vue) ou une actualisation, une bannière **Annuler** apparaît quelques secondes en bas de la fenêtre.", "After a deletion (result, value, dashboard, view) or a refresh, an **Undo** banner shows for a few seconds at the bottom of the window."),
                        tr("Bannière partie trop vite ? Menu Édition › **Annuler** (⌥⌘Z), jusqu'à 30 retours en arrière.", "Banner gone too fast? Edit menu › **Undo** (⌥⌘Z), up to 30 steps back."),
                    ]),
                    .tip(tr("Même « Tout effacer » s'annule, tant que l'app reste ouverte. Mais on évite de tester ça la veille d'un comité de direction.",
                            "Even “Erase everything” can be undone while the app stays open. Still, best not to test that the night before a board meeting.")),
                ]),
            HelpTopic(
                id: .privacy, group: .extra, icon: "lock.fill",
                title: tr("Confidentialité", "Privacy"),
                summary: tr("Vos chiffres restent à la maison.", "Your figures stay home."),
                blocks: [
                    .bullets([
                        tr("**Aucun cloud, aucune synchronisation, aucun envoi** : l'app fonctionne entièrement hors ligne.", "**No cloud, no sync, nothing sent anywhere**: the app works entirely offline."),
                        tr("Les données sont dans un seul fichier, lisible par vous seul : ~/Library/Application Support/Metrixator/metrixator.json.", "Data lives in a single file, readable only by you: ~/Library/Application Support/Metrixator/metrixator.json."),
                        tr("Réglages › **Données** › « Afficher dans le Finder » pour le retrouver (et le sauvegarder, c'est une bonne idée).", "Settings › **Data** › “Show in Finder” to find it (and back it up, which is a good idea)."),
                    ]),
                    .text(tr("Bref, vos chiffres sont aussi bien gardés que la recette secrète de la maison.", "In short, your figures are as well kept as the house's secret recipe.")),
                ]),
            HelpTopic(
                id: .shortcuts, group: .extra, icon: "keyboard.fill",
                title: tr("Raccourcis clavier", "Keyboard shortcuts"),
                summary: tr("Pour épater la galerie (et gagner du temps).", "To impress everyone (and save time)."),
                blocks: [
                    .shortcuts([
                        ("⌘N", tr("Nouveau résultat", "New result")),
                        ("⇧⌘N", tr("Nouveau tableau", "New dashboard")),
                        ("⌥⌘N", tr("Nouvelle vue superposée", "New layered view")),
                        ("⌘E", tr("Saisir la semaine", "Enter the week")),
                        ("⌘R", tr("Actualiser depuis le fichier CSV source", "Refresh from the source CSV file")),
                        ("⌘1 … ⌘4", tr("Période PWK, L4W, QTD, YTD", "Period PWK, L4W, QTD, YTD")),
                        ("⌥⌘← / ⌥⌘→", tr("Semaine précédente / suivante", "Previous / next week")),
                        ("⌥⌘Z", tr("Annuler la dernière suppression", "Undo the last deletion")),
                        ("⇧⌘I", tr("Importer un CSV", "Import CSV")),
                        ("⇧⌘E", tr("Exporter en CSV", "Export CSV")),
                        ("⌘,", tr("Réglages", "Settings")),
                        ("⌘?", tr("Cette aide (bonjour)", "This help (hello)")),
                    ]),
                ]),
            HelpTopic(
                id: .faq, group: .extra, icon: "questionmark.bubble.fill",
                title: tr("Questions fréquentes", "FAQ"),
                summary: tr("Les questions qu'on n'ose pas poser en réunion.", "The questions nobody dares ask in meetings."),
                blocks: [
                    .heading(tr("Pourquoi je ne peux pas saisir la semaine en cours ?", "Why can't I enter the current week?")),
                    .text(tr("Parce qu'elle n'est pas finie. Metrixator attend le dimanche soir, comme tout le monde.", "Because it isn't over yet. Metrixator waits for Sunday night, like everyone else.")),
                    .heading(tr("Pourquoi la progression vs la période précédente n'apparaît pas ?", "Why is the change vs the previous period missing?")),
                    .text(tr("Pour un cumul, elle n'est affichée que si les deux périodes sont complètes : comparer 13 semaines à 9, ce serait tricher.", "For totals, it only shows when both periods are complete: comparing 13 weeks with 9 would be cheating.")),
                    .heading(tr("Mon Y/Y affiche « — ».", "My Y/Y shows “—”.")),
                    .text(tr("Il manque la même semaine de l'an dernier dans l'app, et aucun Y/Y n'a été saisi à la main. Ajoutez l'un ou l'autre.", "Last year's same week isn't in the app, and no Y/Y was typed in. Add either one.")),
                    .heading(tr("J'ai changé la langue, mais les menus restent en français.", "I changed the language but the menus are still in French.")),
                    .text(tr("Les menus de la barre de menus suivent au prochain lancement. Ils sont un peu lents à la détente.", "Menu bar items follow at the next launch. They're a little slow on the uptake.")),
                    .heading(tr("Puis-je partager l'app avec un collègue ?", "Can I share the app with a colleague?")),
                    .text(tr("Oui, mais pas les données : chacun a son fichier. Pour partager des chiffres, passez par l'export CSV.", "Yes, but not the data: everyone has their own file. To share figures, use the CSV export.")),
                    .related([.mistakes, .privacy]),
                ]),
        ]
    }
}
#endif
