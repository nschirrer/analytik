#if os(macOS)
import AppKit
import MetrixatorCore
import SwiftUI
import UniformTypeIdentifiers

/// Réglages (⌘,) : langue, calendrier fiscal, données.
struct SettingsView: View {
    @Environment(MetricStore.self) private var store
    @Environment(Router.self) private var router
    @State private var confirmSample = false
    @State private var confirmErase = false
    /// Onglet affiché (mémorisé d'une ouverture à l'autre).
    @AppStorage("settingsTab") private var tab: SettingsTab = .general

    var body: some View {
        let settings = store.settings
        let cal = settings.calendar
        let currentFY = cal.fiscalYear(containing: store.today)
        TabView(selection: $tab) {
            Form {
                Section(tr("Langue", "Language")) {
                    Picker(tr("Langue de l'interface", "Interface language"), selection: Binding(get: { settings.language }, set: { lang in
                        var s = store.settings
                        s.language = lang
                        L10n.apply(lang)
                        store.updateSettings(s)
                    })) {
                        ForEach(AppLanguage.allCases) { Text($0.label).tag($0) }
                    }
                    Text(tr("Les menus de la barre de menus changent de langue au prochain lancement.",
                            "Menu bar items switch language at next launch."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .tabItem { Label(tr("Général", "General"), systemImage: "gearshape") }
            .tag(SettingsTab.general)
            Form {
                Section(tr("Calendrier fiscal", "Fiscal calendar")) {
                    Picker(tr("L'exercice se termine en", "Fiscal year ends in"), selection: Binding(get: { cal.yearEndMonth }, set: { month in
                        var s = store.settings
                        s.calendar.yearEndMonth = month
                        store.updateSettings(s)
                    })) {
                        ForEach(1...12, id: \.self) { Text(L10n.fullMonthName($0).capitalized).tag($0) }
                    }
                    Picker(tr("Les semaines commencent le", "Weeks start on"), selection: Binding(get: { cal.firstWeekday }, set: { day in
                        var s = store.settings
                        s.calendar.firstWeekday = day
                        store.updateSettings(s)
                    })) {
                        ForEach(1...7, id: \.self) { Text(L10n.weekdayName($0).capitalized).tag($0) }
                    }
                    LabeledContent(tr("Exercice en cours", "Current fiscal year")) {
                        Text("\(L10n.fiscalYear(currentFY)) : \(L10n.date(cal.startOfFiscalYear(currentFY))) → \(L10n.date(cal.endOfFiscalYear(currentFY))) · \(cal.weeksInFiscalYear(currentFY)) \(tr("semaines", "weeks"))")
                            .monospacedDigit()
                    }
                    LabeledContent(tr("Dernière semaine terminée (PWK)", "Last completed week (PWK)")) {
                        Text(L10n.weekLong(store.previousWeek))
                    }
                    Text(tr("L'exercice se termine le dernier \(L10n.weekdayName(cal.firstWeekday == 1 ? 7 : cal.firstWeekday - 1)) du mois choisi. Trimestres de 13 semaines ; la 53e semaine éventuelle rejoint le T4.",
                            "The fiscal year ends on the last \(L10n.weekdayName(cal.firstWeekday == 1 ? 7 : cal.firstWeekday - 1)) of the chosen month. 13-week quarters; a 53rd week, if any, goes to Q4."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .tabItem { Label(tr("Calendrier", "Calendar"), systemImage: "calendar") }
            .tag(SettingsTab.calendar)
            Form {
                Section(tr("Fichier CSV source", "Source CSV file")) {
                    if let link = store.linkedCSV {
                        LabeledContent(tr("Fichier", "File")) {
                            Text(link.path)
                                .font(.caption)
                                .textSelection(.enabled)
                                .lineLimit(2)
                                .truncationMode(.middle)
                        }
                        LabeledContent(tr("Dernière actualisation", "Last refresh")) {
                            Text(link.lastRefresh.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? tr("Jamais", "Never"))
                        }
                        Toggle(tr("Actualiser à l'ouverture de l'app", "Refresh when the app opens"), isOn: Binding(
                            get: { link.refreshOnLaunch }, set: { store.setRefreshOnLaunch($0) }))
                        HStack {
                            Button(tr("Actualiser maintenant", "Refresh now")) {
                                LinkedCSVActions.refresh(store: store, router: router, interactive: true)
                            }
                            Button(tr("Changer de fichier…", "Change file…")) {
                                if LinkedCSVActions.choose(store: store) {
                                    LinkedCSVActions.refresh(store: store, router: router, interactive: true)
                                }
                            }
                            Button(tr("Afficher dans le Finder", "Show in Finder")) {
                                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: link.path)])
                            }
                            Button(tr("Dissocier", "Unlink")) { store.unlinkCSV() }
                        }
                    } else {
                        HStack {
                            Button(tr("Choisir un fichier CSV…", "Choose a CSV file…")) {
                                if LinkedCSVActions.choose(store: store) {
                                    LinkedCSVActions.refresh(store: store, router: router, interactive: true)
                                }
                            }
                            Button(tr("Créer à partir des données actuelles…", "Create from current data…")) {
                                LinkedCSVActions.createFromCurrentData(store: store)
                            }
                        }
                    }
                    Text(tr("Ce fichier sert de base de données : ajoutez-y chaque semaine les nouvelles lignes (resultat ; semaine ; valeur), puis cliquez sur Actualiser (⌘R). Seules les nouvelles valeurs sont ajoutées. Une valeur déjà dans l'app n'est jamais remplacée sans votre accord. Le fichier n'est jamais modifié par l'app.",
                            "This file acts as a database: add the new rows each week (resultat; semaine; valeur), then click Refresh (⌘R). Only new values are added. A value already in the app is never replaced without your consent. The app never modifies the file."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .tabItem { Label(tr("Source CSV", "CSV source"), systemImage: "arrow.triangle.2.circlepath.doc.on.clipboard") }
            .tag(SettingsTab.csv)
            Form {
                Section(tr("Données", "Data")) {
                    LabeledContent(tr("Fichier", "File")) {
                        Text(store.fileURL?.path ?? tr("En mémoire", "In memory"))
                            .font(.caption)
                            .textSelection(.enabled)
                            .lineLimit(2)
                            .truncationMode(.middle)
                    }
                    Text(tr("Les données restent sur ce Mac (fichier lisible par vous seul). Aucune synchronisation cloud.",
                            "Data stays on this Mac (file readable only by you). No cloud sync."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack {
                        Button(tr("Afficher dans le Finder", "Show in Finder")) {
                            if let url = store.fileURL { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                        }
                        Button(tr("Exporter en CSV…", "Export CSV…")) { CSVPanels.exportCSV(store: store) }
                        Button(tr("Importer un CSV…", "Import CSV…")) { CSVPanels.importCSV(store: store) }
                    }
                    HStack {
                        Button(tr("Recharger les données d'exemple…", "Reload sample data…")) { confirmSample = true }
                        Button(tr("Tout effacer…", "Erase everything…"), role: .destructive) { confirmErase = true }
                    }
                    if let error = store.saveError { WarningLabel(message: error) }
                }
            }
            .formStyle(.grouped)
            .tabItem { Label(tr("Données", "Data"), systemImage: "externaldrive") }
            .tag(SettingsTab.data)
        }
        .frame(width: 560)
        .fixedSize(horizontal: false, vertical: true)
        .id(settings.language)
        .confirmationDialog(tr("Remplacer toutes les données par les données d'exemple ?", "Replace all data with the sample data?"),
                            isPresented: $confirmSample) {
            Button(tr("Remplacer", "Replace"), role: .destructive) { store.loadSampleData() }
        } message: {
            Text(tr("Vous pourrez annuler avec ⌥⌘Z.", "You can undo with ⌥⌘Z."))
        }
        .confirmationDialog(tr("Effacer tous les résultats et toutes les valeurs ?", "Erase all results and values?"),
                            isPresented: $confirmErase) {
            Button(tr("Tout effacer", "Erase everything"), role: .destructive) { store.eraseAll() }
        } message: {
            Text(tr("Vous pourrez annuler avec ⌥⌘Z tant que l'app reste ouverte.", "You can undo with ⌥⌘Z while the app stays open."))
        }
    }
}

/// Onglets de la fenêtre Réglages.
enum SettingsTab: String {
    case general, calendar, csv, data
}

/// Bouton « Actualiser » des barres d'outils.
struct RefreshButton: View {
    @Environment(MetricStore.self) private var store
    @Environment(Router.self) private var router

    var body: some View {
        Button {
            LinkedCSVActions.refresh(store: store, router: router, interactive: true)
        } label: {
            Label(tr("Actualiser", "Refresh"), systemImage: "arrow.clockwise")
        }
        .help(help)
    }

    private var help: String {
        guard let link = store.linkedCSV else {
            return tr("Choisir le fichier CSV d'où récupérer les nouvelles valeurs chaque semaine (⌘R)",
                      "Choose the CSV file to fetch new values from each week (⌘R)")
        }
        let last = link.lastRefresh.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? tr("jamais", "never")
        return tr("Récupérer les nouvelles valeurs de « \(link.fileName) » (⌘R) — dernière actualisation : \(last)",
                  "Fetch new values from “\(link.fileName)” (⌘R) — last refresh: \(last)")
    }
}

/// Fichier CSV source : choix et actualisation.
@MainActor
enum LinkedCSVActions {
    /// Demande le fichier source. Renvoie vrai si un fichier a été choisi.
    @discardableResult
    static func choose(store: MetricStore) -> Bool {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.commaSeparatedText, .plainText]
        panel.allowsMultipleSelection = false
        panel.prompt = tr("Choisir", "Choose")
        panel.message = tr("Fichier CSV mis à jour chaque semaine. Colonnes : resultat ; semaine (AAAA-MM-JJ) ; valeur ; yoy_saisi (optionnel)",
                           "CSV file updated every week. Columns: resultat; semaine (YYYY-MM-DD); valeur; yoy_saisi (optional)")
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        store.linkCSV(at: url)
        return true
    }

    /// Crée le fichier source à partir des valeurs déjà dans l'app (bon format, à compléter ensuite chaque semaine).
    static func createFromCurrentData(store: MetricStore) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "metrixator-donnees.csv"
        panel.message = tr("Le fichier contiendra toutes les valeurs actuelles ; ajoutez-y ensuite les nouvelles lignes chaque semaine.",
                           "The file will contain all current values; then add new rows to it each week.")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try ("\u{FEFF}" + store.exportCSV()).write(to: url, atomically: true, encoding: .utf8)
            store.linkCSV(at: url)
            try store.refreshFromLinkedCSV()
        } catch {
            CSVPanels.alert(tr("Création impossible", "Could not create the file"), error.localizedDescription)
        }
    }

    /// Récupère les nouvelles valeurs du fichier source.
    /// - Parameter interactive: vrai quand l'utilisateur a cliqué (fenêtres d'erreur et de détail) ;
    ///   faux à l'ouverture de l'app (simple bannière, et seulement s'il y a du nouveau ou un problème).
    static func refresh(store: MetricStore, router: Router, interactive: Bool) {
        if store.linkedCSV == nil {
            guard interactive, choose(store: store) else { return }
        }
        let report: CSV.ImportReport
        do {
            report = try store.refreshFromLinkedCSV()
        } catch {
            let message = (error as? MetrixError)?.message ?? error.localizedDescription
            if interactive {
                CSVPanels.alert(tr("Actualisation impossible", "Refresh failed"), message)
            } else {
                router.notice = message
            }
            return
        }
        if interactive, !report.changed.isEmpty || !report.errors.isEmpty {
            showDetails(report, store: store, router: router)
        } else if report.hasChanges {
            announce(report, store: store, router: router)
        } else if interactive || !report.changed.isEmpty || !report.errors.isEmpty {
            router.notice = report.refreshSummary
        }
    }

    private static func announce(_ report: CSV.ImportReport, store: MetricStore, router: Router) {
        router.notice = nil
        router.refreshMessage = report.refreshSummary
        router.toast = report.refreshSummary
    }

    /// Fenêtre de détail : lignes en erreur, valeurs différentes, avec la possibilité de les remplacer.
    private static func showDetails(_ report: CSV.ImportReport, store: MetricStore, router: Router) {
        var details: [String] = []
        if !report.changed.isEmpty {
            details.append(tr("Valeurs différentes de celles de l'app (lignes) : ", "Values that differ from the app (lines): ")
                           + report.changed.prefix(15).map(String.init).joined(separator: ", ")
                           + (report.changed.count > 15 ? "…" : ""))
        }
        details += report.errors.prefix(8).map { tr("Ligne \($0.line) : \($0.message)", "Line \($0.line): \($0.message)") }
        let a = NSAlert()
        a.messageText = report.refreshSummary
        a.informativeText = details.joined(separator: "\n")
        a.addButton(withTitle: "OK")
        if !report.changed.isEmpty {
            a.addButton(withTitle: tr("Remplacer par les valeurs du fichier", "Replace with the file's values"))
        }
        let answer = a.runModal()
        if answer == .alertSecondButtonReturn {
            do {
                let replaced = try store.refreshFromLinkedCSV(replacingChanged: true)
                announce(replaced, store: store, router: router)
            } catch {
                CSVPanels.alert(tr("Actualisation impossible", "Refresh failed"), error.localizedDescription)
            }
        } else if report.hasChanges {
            announce(report, store: store, router: router)
        }
    }
}

/// Fenêtres d'import / export CSV.
@MainActor
enum CSVPanels {
    static func exportCSV(store: MetricStore) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "metrixator-\(store.today.iso).csv"
        panel.message = tr("Export de toutes les valeurs hebdomadaires", "Export of all weekly values")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            // BOM UTF-8 pour qu'Excel affiche correctement les accents.
            try ("\u{FEFF}" + store.exportCSV()).write(to: url, atomically: true, encoding: .utf8)
        } catch {
            alert(tr("Export impossible", "Export failed"), error.localizedDescription)
        }
    }

    static func importCSV(store: MetricStore) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.commaSeparatedText, .plainText]
        panel.allowsMultipleSelection = false
        panel.message = tr("Colonnes attendues : resultat ; semaine (AAAA-MM-JJ) ; valeur ; yoy_saisi (optionnel)",
                           "Expected columns: resultat; semaine (YYYY-MM-DD); valeur; yoy_saisi (optional)")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            let report = store.importCSV(text)
            var details = report.errors.prefix(8).map { tr("Ligne \($0.line) : \($0.message)", "Line \($0.line): \($0.message)") }
            if !report.duplicates.isEmpty {
                details.append(tr("Doublons bloqués (lignes) : ", "Blocked duplicates (lines): ")
                               + report.duplicates.prefix(15).map(String.init).joined(separator: ", ")
                               + (report.duplicates.count > 15 ? "…" : ""))
            }
            alert(report.summary, details.joined(separator: "\n"))
        } catch {
            alert(tr("Import impossible", "Import failed"), error.localizedDescription)
        }
    }

    static func alert(_ title: String, _ message: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = message
        a.runModal()
    }
}
#endif
