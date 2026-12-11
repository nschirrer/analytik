#if os(macOS)
import AppKit
import MetrixatorCore
import SwiftUI

/// Raccourci de traduction pour l'interface.
func tr(_ fr: String, _ en: String) -> String { L10n.tr(fr, en) }

/// Références partagées (utilisées par le délégué d'app pour le mode capture d'écran).
@MainActor
enum AppEnvironment {
    static var store: MetricStore!
    static var router: Router!
    static var snapshot: SnapshotMode?
    /// Actualisation automatique depuis le fichier CSV source déjà faite pour ce lancement.
    static var refreshedAtLaunch = false
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Nécessaire quand l'exécutable est lancé hors d'un paquet .app (swift run, Xcode).
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        if let snapshot = AppEnvironment.snapshot {
            Task { @MainActor in await snapshot.run() }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct MetrixatorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store: MetricStore
    @State private var router = Router()

    init() {
        let snapshot = SnapshotMode.fromArguments()
        let store: MetricStore
        if let snapshot {
            store = MetricStore(fileURL: snapshot.dataURL, seedWithSampleData: true)
        } else {
            store = MetricStore(fileURL: MetricStore.defaultFileURL(), seedWithSampleData: true)
        }
        L10n.apply(store.settings.language)
        _store = State(initialValue: store)
        AppEnvironment.store = store
        AppEnvironment.snapshot = snapshot
    }

    var body: some Scene {
        WindowGroup("Metrixator", id: "main") {
            RootView()
                .environment(store)
                .environment(router)
                .frame(minWidth: 960, minHeight: 620)
                .onAppear { AppEnvironment.router = router }
        }
        .defaultSize(width: 1360, height: 860)
        .commands { AppCommands(store: store, router: router) }

        Settings {
            SettingsView()
                .environment(store)
                .environment(router)
        }

        Window(tr("Aide de Metrixator", "Metrixator Help"), id: "help") {
            HelpView()
                .environment(store)
        }
        .defaultSize(width: 960, height: 680)
    }
}

/// Menus de l'app.
struct AppCommands: Commands {
    let store: MetricStore
    let router: Router

    @Environment(\.openWindow) var openWindow

    private func openHelp(_ topic: HelpTopic.ID) {
        UserDefaults.standard.set(topic.rawValue, forKey: "helpTopic")
        openWindow(id: "help")
    }

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button(tr("Nouveau résultat…", "New result…")) { router.newMetric() }
                .keyboardShortcut("n")
            Button(tr("Nouveau tableau…", "New dashboard…")) { router.dashboardName = DashboardNameRequest(dashboardID: nil) }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            Button(tr("Nouvelle vue superposée…", "New layered view…")) { router.layeredEditor = LayeredEditorRequest(viewID: nil) }
                .keyboardShortcut("n", modifiers: [.command, .option])
            Button(tr("Saisir la semaine…", "Enter the week…")) { router.showWeeklyEntry = true }
                .keyboardShortcut("e")
            Divider()
            Button(store.linkedCSV == nil ? tr("Choisir le fichier CSV source…", "Choose source CSV file…")
                                          : tr("Actualiser les données", "Refresh data")) {
                LinkedCSVActions.refresh(store: store, router: router, interactive: true)
            }
            .keyboardShortcut("r")
            Button(tr("Importer un CSV…", "Import CSV…")) { CSVPanels.importCSV(store: store) }
                .keyboardShortcut("i", modifiers: [.command, .shift])
            Button(tr("Exporter en CSV…", "Export CSV…")) { CSVPanels.exportCSV(store: store) }
                .keyboardShortcut("e", modifiers: [.command, .shift])
        }
        CommandGroup(after: .undoRedo) {
            Button(store.undoLabel.map { tr("Annuler : \($0)", "Undo: \($0)") } ?? tr("Annuler la suppression", "Undo deletion")) {
                store.undo()
                router.toast = nil
            }
            .keyboardShortcut("z", modifiers: [.command, .option])
            .disabled(!store.canUndo)
        }
        CommandGroup(replacing: .help) {
            Button(tr("Aide de Metrixator", "Metrixator Help")) { openHelp(.welcome) }
                .keyboardShortcut("?", modifiers: .command)
            Divider()
            Button(tr("Premiers pas", "Getting started")) { openHelp(.welcome) }
            Button(tr("Vues superposées", "Layered views")) { openHelp(.layeredViews) }
            Button(tr("Fichier CSV source", "Source CSV file")) { openHelp(.linkedCSV) }
            Button(tr("Raccourcis clavier", "Keyboard shortcuts")) { openHelp(.shortcuts) }
        }
        CommandMenu(tr("Période", "Period")) {
            Button("PWK — " + PeriodKind.pwk.label) { store.setPeriod(.pwk) }.keyboardShortcut("1")
            Button("L4W — " + PeriodKind.l4w.label) { store.setPeriod(.l4w) }.keyboardShortcut("2")
            Button("QTD — " + PeriodKind.qtd.label) { store.setPeriod(.qtd) }.keyboardShortcut("3")
            Button("YTD — " + PeriodKind.ytd.label) { store.setPeriod(.ytd) }.keyboardShortcut("4")
            Divider()
            Button(tr("Semaine précédente", "Previous week")) { router.weekOffset -= 1 }
                .keyboardShortcut(.leftArrow, modifiers: [.command, .option])
            Button(tr("Semaine suivante", "Next week")) { router.weekOffset = min(0, router.weekOffset + 1) }
                .keyboardShortcut(.rightArrow, modifiers: [.command, .option])
            Button(tr("Revenir à la dernière semaine (PWK)", "Back to last week (PWK)")) { router.weekOffset = 0 }
        }
    }
}
#endif
