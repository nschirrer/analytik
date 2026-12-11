#if os(macOS)
import MetrixatorCore
import SwiftUI

struct RootView: View {
    @Environment(MetricStore.self) private var store
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router
        NavigationSplitView {
            List(selection: $router.section) {
                Label(tr("Tableau de synthèse", "Dashboard"), systemImage: "square.grid.2x2")
                    .tag(Router.Section.dashboard)
                Label(tr("Résultats suivis", "Tracked results"), systemImage: "list.bullet.rectangle")
                    .tag(Router.Section.list)
                Section(tr("Mes tableaux", "My dashboards")) {
                    ForEach(store.dashboards) { dashboard in
                        Label(dashboard.name, systemImage: "rectangle.3.group")
                            .tag(Router.Section.custom(dashboard.id))
                            .contextMenu { DashboardMenu(dashboard: dashboard) }
                    }
                    .onMove { offsets, destination in
                        store.moveDashboards(fromOffsets: offsets, toOffset: destination)
                    }
                    Button {
                        router.dashboardName = DashboardNameRequest(dashboardID: nil)
                    } label: {
                        Label(tr("Nouveau tableau…", "New dashboard…"), systemImage: "plus")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help(tr("Créer un tableau personnalisé, par exemple un par rayon (⇧⌘N)",
                             "Create a custom dashboard, for example one per department (⇧⌘N)"))
                }
                Section(tr("Mes vues superposées", "My layered views")) {
                    ForEach(store.layeredViews) { view in
                        Label(view.name, systemImage: "square.3.layers.3d")
                            .tag(Router.Section.layered(view.id))
                            .contextMenu { LayeredViewMenu(view: view) }
                    }
                    .onMove { offsets, destination in
                        store.moveLayeredViews(fromOffsets: offsets, toOffset: destination)
                    }
                    Button {
                        router.layeredEditor = LayeredEditorRequest(viewID: nil)
                    } label: {
                        Label(tr("Nouvelle vue superposée…", "New layered view…"), systemImage: "plus")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help(tr("Superposer plusieurs résultats pour suivre leur influence les uns sur les autres (⌥⌘N)",
                             "Layer several results to follow how they influence each other (⌥⌘N)"))
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 210, max: 280)
        } detail: {
            NavigationStack(path: $router.path) {
                Group {
                    switch router.section ?? .dashboard {
                    case .dashboard: DashboardView()
                    case .list: MetricListView()
                    case .custom(let id): DashboardView(dashboardID: id).id(id)
                    case .layered(let id): LayeredViewScreen(viewID: id).id(id)
                    }
                }
                .navigationDestination(for: UUID.self) { id in
                    MetricDetailView(metricID: id)
                }
            }
        }
        .onChange(of: router.section) {
            router.path.removeAll()
        }
        .sheet(item: $router.editor) { request in
            MetricEditorView(metricID: request.metricID, initialDashboardID: request.dashboardID)
                .environment(store)
                .environment(router)
        }
        .onChange(of: store.dashboards.map(\.id)) {
            // Le tableau affiché vient d'être supprimé (ou les données effacées) : retour au tableau de synthèse.
            if let id = router.currentDashboardID, store.dashboard(id) == nil { router.section = .dashboard }
        }
        .onChange(of: store.layeredViews.map(\.id)) {
            if let id = router.currentLayeredID, store.layeredView(id) == nil { router.section = .dashboard }
        }
        .sheet(item: $router.layeredEditor) { request in
            LayeredViewEditor(viewID: request.viewID)
                .environment(store)
                .environment(router)
        }
        .sheet(item: $router.dashboardName) { request in
            DashboardNameSheet(dashboardID: request.dashboardID)
                .environment(store)
                .environment(router)
        }
        .sheet(isPresented: $router.showWeeklyEntry) {
            WeeklyEntryView()
                .environment(store)
                .environment(router)
        }
        .overlay(alignment: .bottom) {
            UndoToast()
        }
        .alert(tr("Données", "Data"), isPresented: Binding(get: { store.loadIssue != nil }, set: { if !$0 { store.loadIssue = nil } })) {
            Button("OK") { store.loadIssue = nil }
        } message: {
            Text(store.loadIssue ?? "")
        }
        .task {
            // Fichier CSV source : nouvelles valeurs récupérées à l'ouverture de l'app.
            if AppEnvironment.snapshot == nil, !AppEnvironment.refreshedAtLaunch, store.linkedCSV?.refreshOnLaunch == true {
                AppEnvironment.refreshedAtLaunch = true
                LinkedCSVActions.refresh(store: store, router: router, interactive: false)
            }
        }
        .background(WindowConfigurator())
        .id(store.settings.language)
    }
}

/// Bannière « … supprimé · Annuler » affichée quelques secondes après une suppression.
struct UndoToast: View {
    @Environment(MetricStore.self) private var store
    @Environment(Router.self) private var router

    var body: some View {
        if router.toast == nil, let notice = router.notice {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.circle")
                    .foregroundStyle(.secondary)
                Text(notice)
                    .lineLimit(2)
                Button {
                    router.notice = nil
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: Capsule())
            .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
            .padding(.bottom, 24)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .task(id: notice) {
                try? await Task.sleep(for: .seconds(6))
                if router.notice == notice { router.notice = nil }
            }
        } else if let message = router.toast {
            HStack(spacing: 12) {
                Image(systemName: router.toastIcon)
                    .foregroundStyle(.secondary)
                Text(message)
                    .lineLimit(1)
                Button(tr("Annuler", "Undo")) {
                    store.undo()
                    router.toast = nil
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                Button {
                    router.toast = nil
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: Capsule())
            .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
            .padding(.bottom, 24)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .task(id: message) {
                try? await Task.sleep(for: .seconds(8))
                if router.toast == message { router.toast = nil }
            }
        }
    }
}
#endif
