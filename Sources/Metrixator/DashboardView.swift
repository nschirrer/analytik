#if os(macOS)
import MetrixatorCore
import SwiftUI

/// Tableau de synthèse (`dashboardID == nil`) ou tableau personnalisé.
struct DashboardView: View {
    @Environment(MetricStore.self) private var store
    @Environment(Router.self) private var router
    var dashboardID: UUID?
    @State private var showMembers = false

    var body: some View {
        let reference = router.referenceWeek(in: store)
        let dashboard = dashboardID.flatMap { store.dashboard($0) }
        let visible = dashboardID.map { store.metrics(inDashboard: $0) } ?? store.metrics.filter(\.showOnDashboard)
        Group {
            if store.metrics.isEmpty {
                ContentUnavailableView {
                    Label(tr("Aucun résultat suivi", "No tracked results"), systemImage: "chart.bar.doc.horizontal")
                } description: {
                    Text(tr("Créez les chiffres à suivre ce trimestre, puis saisissez leurs valeurs chaque semaine.",
                            "Create the figures to track this quarter, then enter their values each week."))
                } actions: {
                    Button(tr("Ajouter un résultat", "Add a result")) { router.newMetric() }
                        .buttonStyle(.borderedProminent)
                    Button(tr("Charger les données d'exemple", "Load sample data")) { store.loadSampleData() }
                }
            } else if dashboardID != nil, visible.isEmpty {
                ContentUnavailableView {
                    Label(tr("Ce tableau est vide", "This dashboard is empty"), systemImage: "rectangle.3.group")
                } description: {
                    Text(tr("Choisissez les résultats à afficher ici. Un résultat peut figurer dans plusieurs tableaux.",
                            "Choose the results to show here. A result can appear on several dashboards."))
                } actions: {
                    Button(tr("Choisir les résultats…", "Choose results…")) { showMembers = true }
                        .buttonStyle(.borderedProminent)
                    Button(tr("Nouveau résultat…", "New result…")) { router.newMetric() }
                }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        DashboardHeader(reference: reference, hidden: dashboardID == nil ? store.metrics.count - visible.count : 0)
                        if visible.isEmpty {
                            Text(tr("Tous les résultats sont masqués. Affichez-les depuis « Résultats suivis ».",
                                    "All results are hidden. Show them from “Tracked results”."))
                                .foregroundStyle(.secondary)
                                .padding(.top, 40)
                                .frame(maxWidth: .infinity)
                        }
                        MasonryLayout(minColumnWidth: 270, spacing: 14) {
                            ForEach(visible) { metric in
                                MetricTile(metric: metric, period: store.settings.period, reference: reference)
                                    .onTapGesture { router.path.append(metric.id) }
                                    .contextMenu { TileMenu(metric: metric, dashboardID: dashboardID) }
                            }
                        }
                    }
                    .padding(.horizontal, Theme.contentInset)
                    .padding(.top, 6)
                    .padding(.bottom, 20)
                }
            }
        }
        .screenBackground()
        .navigationTitle(dashboardID == nil ? tr("Tableau de synthèse", "Dashboard") : (dashboard?.name ?? ""))
        .toolbar { dashboardToolbar(reference: reference) }
    }
}

extension DashboardView {
    /// Barre d'outils en trois groupes bien séparés : période (au centre), semaine de référence, actions.
    @ToolbarContentBuilder
    func dashboardToolbar(reference: FiscalWeek) -> some ToolbarContent {
        ToolbarItem(placement: .principal) {
            PeriodSwitcher()
        }
        ToolbarItem(placement: .primaryAction) {
            WeekNavigator(reference: reference)
        }
        ToolbarGroupGap()
        ToolbarItemGroup(placement: .primaryAction) {
            RefreshButton()
            Button {
                router.showWeeklyEntry = true
            } label: {
                Label(tr("Saisir la semaine", "Enter the week"), systemImage: "square.and.pencil")
            }
            .help(tr("Saisir les valeurs de la semaine pour tous les résultats (⌘E)", "Enter this week's values for all results (⌘E)"))
            Button {
                router.newMetric()
            } label: {
                Label(tr("Nouveau résultat", "New result"), systemImage: "plus")
            }
            .help(tr("Ajouter un résultat à suivre (⌘N)", "Add a result to track (⌘N)"))
        }
        if let dashboardID {
            ToolbarGroupGap()
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    showMembers.toggle()
                } label: {
                    Label(tr("Résultats du tableau", "Dashboard results"), systemImage: "checklist")
                }
                .help(tr("Choisir les résultats affichés sur ce tableau", "Choose the results shown on this dashboard"))
                .popover(isPresented: $showMembers, arrowEdge: .bottom) {
                    DashboardMembersPicker(dashboardID: dashboardID)
                        .environment(store)
                }
                if let dashboard = store.dashboard(dashboardID) {
                    Menu {
                        DashboardMenu(dashboard: dashboard)
                    } label: {
                        Label(tr("Tableau", "Dashboard"), systemImage: "ellipsis.circle")
                    }
                    .help(tr("Renommer ou supprimer ce tableau", "Rename or delete this dashboard"))
                }
            }
        }
    }
}

/// Espace entre deux groupes de boutons de la barre d'outils.
/// À partir de macOS 26, chaque groupe a alors sa propre capsule de verre ; avant, un simple écart.
struct ToolbarGroupGap: ToolbarContent {
    var body: some ToolbarContent {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            ToolbarSpacer(.fixed, placement: .primaryAction)
        } else {
            ToolbarItem(placement: .primaryAction) { Color.clear.frame(width: 10, height: 1) }
        }
        #else
        ToolbarItem(placement: .primaryAction) { Color.clear.frame(width: 10, height: 1) }
        #endif
    }
}

/// Sélecteur de période : la période choisie est mise en avant en bleu (couleur d'accentuation).
struct PeriodSwitcher: View {
    @Environment(MetricStore.self) private var store
    @Namespace private var selection

    var body: some View {
        HStack(spacing: 2) {
            ForEach(PeriodKind.allCases) { period in
                let selected = store.settings.period == period
                Button {
                    withAnimation(.snappy(duration: 0.25)) { store.setPeriod(period) }
                } label: {
                    Text(period.shortLabel)
                        .font(.system(size: 13, weight: selected ? .semibold : .medium))
                        .foregroundStyle(selected ? Color.white : Color.primary.opacity(0.7))
                        .frame(width: 54, height: 24)
                        .background {
                            if selected {
                                Capsule()
                                    .fill(Color.accentColor)
                                    .matchedGeometryEffect(id: "selection", in: selection)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help("\(period.label) (⌘\((PeriodKind.allCases.firstIndex(of: period) ?? 0) + 1))")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .background {
            // À partir de macOS 26, la barre d'outils dessine déjà une capsule de verre autour.
            if #unavailable(macOS 26.0) {
                Capsule().fill(Color.primary.opacity(0.07))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tr("Période", "Period"))
    }
}

/// Semaine de référence : ‹ S10 FY27 ›. En orange quand on regarde une semaine plus ancienne que la dernière terminée.
struct WeekNavigator: View {
    @Environment(Router.self) private var router
    let reference: FiscalWeek

    var body: some View {
        let isLatest = router.weekOffset == 0
        HStack(spacing: 0) {
            Button {
                router.weekOffset -= 1
            } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .help(tr("Semaine précédente (⌥⌘←)", "Previous week (⌥⌘←)"))
            Button {
                router.weekOffset = 0
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: isLatest ? "calendar" : "clock.arrow.circlepath")
                        .font(.system(size: 12))
                    Text(L10n.weekShort(reference))
                        .monospacedDigit()
                        .fontWeight(.medium)
                }
                .foregroundStyle(isLatest ? Color.primary : Theme.warning)
                .frame(minWidth: 96, minHeight: 26)
                .contentShape(Rectangle())
            }
            .help(isLatest
                  ? tr("Semaine de référence : dernière semaine terminée (\(L10n.weekLong(reference)))",
                       "Reference week: last completed week (\(L10n.weekLong(reference)))")
                  : tr("Semaine plus ancienne affichée (\(L10n.weekLong(reference))) — cliquer pour revenir à la dernière semaine terminée",
                       "Showing an older week (\(L10n.weekLong(reference))) — click to go back to the last completed week"))
            Button {
                router.weekOffset = min(0, router.weekOffset + 1)
            } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .disabled(isLatest)
            .help(tr("Semaine suivante (⌥⌘→)", "Next week (⌥⌘→)"))
        }
        .buttonStyle(.borderless)
    }
}

struct DashboardHeader: View {
    @Environment(MetricStore.self) private var store
    let reference: FiscalWeek
    let hidden: Int

    var body: some View {
        let period = store.settings.period
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(period.label)
                .font(.title2.weight(.semibold))
            Text(L10n.periodCaption(period, reference: reference, calendar: store.calendar))
                .font(.title3)
                .foregroundStyle(.secondary)
            Spacer()
            if hidden > 0 {
                Text(tr("\(hidden) masqué(s)", "\(hidden) hidden"))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct TileMenu: View {
    @Environment(MetricStore.self) private var store
    @Environment(Router.self) private var router
    let metric: Metric
    /// Tableau personnalisé dans lequel le menu est ouvert (`nil` : tableau de synthèse ou liste).
    var dashboardID: UUID?

    var body: some View {
        Button(tr("Ouvrir le détail", "Open details")) { router.path.append(metric.id) }
        Button(tr("Modifier…", "Edit…")) { router.editor = EditorRequest(metricID: metric.id) }
        Menu(tr("Format d'affichage", "Display format")) {
            ForEach(DisplayStyle.allCases) { style in
                Button {
                    var m = metric
                    m.display = style
                    try? store.updateMetric(m)
                } label: {
                    if style == metric.display {
                        Label(style.label, systemImage: "checkmark")
                    } else {
                        Text(style.label)
                    }
                }
            }
        }
        Menu(tr("Tableaux", "Dashboards")) {
            Button {
                var m = metric
                m.showOnDashboard.toggle()
                try? store.updateMetric(m)
            } label: {
                checkable(tr("Tableau de synthèse", "Dashboard"), checked: metric.showOnDashboard)
            }
            if !store.dashboards.isEmpty { Divider() }
            ForEach(store.dashboards) { dashboard in
                let included = dashboard.metricIDs.contains(metric.id)
                Button {
                    store.setMetric(metric.id, inDashboard: dashboard.id, included: !included)
                } label: {
                    checkable(dashboard.name, checked: included)
                }
            }
            Divider()
            Button(tr("Nouveau tableau…", "New dashboard…")) {
                router.dashboardName = DashboardNameRequest(dashboardID: nil)
            }
        }
        if let dashboardID, let dashboard = store.dashboard(dashboardID),
           let position = dashboard.metricIDs.firstIndex(of: metric.id) {
            Button(tr("Déplacer vers le début", "Move earlier")) {
                store.moveMetrics(inDashboard: dashboardID, fromOffsets: IndexSet(integer: position), toOffset: position - 1)
            }
            .disabled(position == 0)
            Button(tr("Déplacer vers la fin", "Move later")) {
                store.moveMetrics(inDashboard: dashboardID, fromOffsets: IndexSet(integer: position), toOffset: position + 2)
            }
            .disabled(position == dashboard.metricIDs.count - 1)
            Button(tr("Retirer de ce tableau", "Remove from this dashboard")) {
                store.setMetric(metric.id, inDashboard: dashboardID, included: false)
            }
        } else if metric.showOnDashboard {
            Button(tr("Masquer du tableau de synthèse", "Hide from the dashboard")) {
                var m = metric
                m.showOnDashboard = false
                try? store.updateMetric(m)
            }
        }
        Divider()
        Button(tr("Supprimer", "Delete"), role: .destructive) {
            store.deleteMetric(metric.id)
            router.toast = store.undoLabel
        }
    }
}

extension TileMenu {
    @ViewBuilder
    func checkable(_ title: String, checked: Bool) -> some View {
        if checked {
            Label(title, systemImage: "checkmark")
        } else {
            Text(title)
        }
    }
}

/// Menu d'un tableau personnalisé (barre latérale et barre d'outils).
struct DashboardMenu: View {
    @Environment(MetricStore.self) private var store
    @Environment(Router.self) private var router
    let dashboard: Dashboard

    var body: some View {
        Button(tr("Renommer…", "Rename…")) {
            router.dashboardName = DashboardNameRequest(dashboardID: dashboard.id)
        }
        Divider()
        Button(tr("Supprimer le tableau", "Delete dashboard"), role: .destructive) {
            if router.currentDashboardID == dashboard.id { router.section = .dashboard }
            store.deleteDashboard(dashboard.id)
            router.toast = store.undoLabel
        }
    }
}

/// Liste à cocher des résultats d'un tableau personnalisé.
struct DashboardMembersPicker: View {
    @Environment(MetricStore.self) private var store
    let dashboardID: UUID

    var body: some View {
        let members = Set(store.dashboard(dashboardID)?.metricIDs ?? [])
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("Résultats affichés sur ce tableau", "Results shown on this dashboard"))
                .font(.headline)
            Text(tr("Un résultat peut figurer dans plusieurs tableaux.", "A result can appear on several dashboards."))
                .font(.caption)
                .foregroundStyle(.secondary)
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(store.metrics) { metric in
                        Toggle(isOn: Binding(get: { members.contains(metric.id) },
                                             set: { store.setMetric(metric.id, inDashboard: dashboardID, included: $0) })) {
                            HStack(spacing: 6) {
                                Circle().fill(Theme.color(metric.color)).frame(width: 8, height: 8)
                                Text(metric.name).lineLimit(1)
                            }
                        }
                        .toggleStyle(.checkbox)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 2)
            }
            .frame(maxHeight: 360)
        }
        .padding(14)
        .frame(width: 300)
    }
}

/// Feuille de création ou de renommage d'un tableau personnalisé.
struct DashboardNameSheet: View {
    @Environment(MetricStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    let dashboardID: UUID?

    @State private var name = ""
    @State private var touched = false

    var body: some View {
        let error = Validator.validateDashboardName(name, among: store.dashboards, excluding: dashboardID)
        VStack(alignment: .leading, spacing: 12) {
            Text(dashboardID == nil ? tr("Nouveau tableau", "New dashboard") : tr("Renommer le tableau", "Rename dashboard"))
                .font(.headline)
            HStack {
                TextField(tr("Nom", "Name"), text: $name, prompt: Text(tr("ex. Rayon accessoires", "e.g. Accessories department")))
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: name) { touched = true }
                    .onSubmit { save() }
                if touched { WarningIcon(message: error?.message) }
            }
            if touched, let error {
                WarningLabel(message: error.message)
            } else if dashboardID == nil {
                Text(tr("Le tableau apparaît dans la barre latérale. Vous choisissez ensuite les résultats à y afficher.",
                        "The dashboard appears in the sidebar. You then choose the results to show on it."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button(tr("Annuler", "Cancel")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(dashboardID == nil ? tr("Créer le tableau", "Create dashboard") : tr("Renommer", "Rename")) { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(error != nil)
            }
        }
        .padding(20)
        .frame(width: 400)
        .onAppear {
            if let dashboardID, let existing = store.dashboard(dashboardID) { name = existing.name }
        }
    }

    private func save() {
        do {
            if let dashboardID {
                try store.renameDashboard(dashboardID, to: name)
            } else {
                let created = try store.addDashboard(name: name)
                router.section = .custom(created.id)
            }
            dismiss()
        } catch {
            touched = true
        }
    }
}

/// Disposition en colonnes « maçonnerie » : chaque tuile va dans la colonne la moins haute.
struct MasonryLayout: Layout {
    var minColumnWidth: CGFloat = 270
    var spacing: CGFloat = 14

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = resolvedWidth(proposal.width)
        let frames = frames(width: width, subviews: subviews)
        let height = frames.map(\.maxY).max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = frames(width: bounds.width, subviews: subviews)
        for (index, frame) in frames.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                                  anchor: .topLeading,
                                  proposal: ProposedViewSize(width: frame.width, height: frame.height))
        }
    }

    private func resolvedWidth(_ proposed: CGFloat?) -> CGFloat {
        guard let proposed, proposed.isFinite, proposed > 0 else { return 1100 }
        return proposed
    }

    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        let columns = max(1, Int((width + spacing) / (minColumnWidth + spacing)))
        let columnWidth = (width - CGFloat(columns - 1) * spacing) / CGFloat(columns)
        var heights = Array(repeating: CGFloat(0), count: columns)
        var result: [CGRect] = []
        for subview in subviews {
            let height = subview.sizeThatFits(ProposedViewSize(width: columnWidth, height: nil)).height
            var column = 0
            for c in 1..<columns where heights[c] < heights[column] - 1 { column = c }
            result.append(CGRect(x: CGFloat(column) * (columnWidth + spacing), y: heights[column], width: columnWidth, height: height))
            heights[column] += height + spacing
        }
        return result
    }
}
#endif
