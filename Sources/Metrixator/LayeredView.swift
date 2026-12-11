#if os(macOS)
import Charts
import MetrixatorCore
import SwiftUI

/// Demande d'ouverture de l'éditeur de vue superposée (`viewID == nil` : création).
struct LayeredEditorRequest: Identifiable, Hashable {
    let id = UUID()
    let viewID: UUID?
}

/// Couleurs d'une vue : la couleur de chaque résultat, ou une autre si deux résultats ont la même.
func layerColors(_ metrics: [Metric]) -> [UUID: Color] {
    var used = Set<MetricColor>()
    var result: [UUID: Color] = [:]
    for m in metrics {
        let c = used.contains(m.color) ? (MetricColor.allCases.first { !used.contains($0) } ?? m.color) : m.color
        used.insert(c)
        result[m.id] = Theme.color(c)
    }
    return result
}

/// Écran d'une vue superposée : graphique en base 100, relations entre résultats, valeurs réelles.
struct LayeredViewScreen: View {
    @Environment(MetricStore.self) private var store
    @Environment(Router.self) private var router
    let viewID: UUID

    var body: some View {
        let reference = router.referenceWeek(in: store)
        let view = store.layeredView(viewID)
        let metrics = store.metrics(inLayeredView: viewID)
        let weeks = Layering.weeks(for: store.settings.period, reference: reference, calendar: store.calendar)
        let colors = layerColors(metrics)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(tr("Influence des résultats", "How results relate"))
                        .font(.title2.weight(.semibold))
                    Text(Layering.caption(for: store.settings.period, weeks: weeks))
                        .font(.title3)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                if let view, metrics.count >= LayeredView.minMetrics {
                    LayeredChartCard(view: view, metrics: metrics, weeks: weeks, colors: colors)
                    RelationshipsCard(metrics: metrics, weeks: weeks, colors: colors)
                    LayeredTableCard(metrics: metrics, weeks: weeks, colors: colors)
                } else {
                    VStack(spacing: 12) {
                        Text(tr("Cette vue a besoin d'au moins \(LayeredView.minMetrics) résultats.",
                                "This view needs at least \(LayeredView.minMetrics) results."))
                            .foregroundStyle(.secondary)
                        Button(tr("Choisir les résultats…", "Choose results…")) {
                            router.layeredEditor = LayeredEditorRequest(viewID: viewID)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                    .card()
                }
            }
            .padding(.horizontal, Theme.contentInset)
            .padding(.top, 6)
            .padding(.bottom, 20)
        }
        .screenBackground()
        .navigationTitle(view?.name ?? "")
        .toolbar {
            ToolbarItem(placement: .principal) { PeriodSwitcher() }
            ToolbarItem(placement: .primaryAction) { WeekNavigator(reference: reference) }
            ToolbarGroupGap()
            ToolbarItemGroup(placement: .primaryAction) {
                RefreshButton()
                Button {
                    router.layeredEditor = LayeredEditorRequest(viewID: viewID)
                } label: {
                    Label(tr("Modifier la vue", "Edit view"), systemImage: "slider.horizontal.3")
                }
                .help(tr("Changer les résultats superposés ou le type de superposition", "Change the layered results or the layering type"))
                if let view {
                    Menu {
                        LayeredViewMenu(view: view)
                    } label: {
                        Label(tr("Vue", "View"), systemImage: "ellipsis.circle")
                    }
                    .help(tr("Modifier ou supprimer cette vue", "Edit or delete this view"))
                }
            }
        }
    }
}

/// Menu d'une vue superposée (barre latérale et barre d'outils).
struct LayeredViewMenu: View {
    @Environment(MetricStore.self) private var store
    @Environment(Router.self) private var router
    let view: LayeredView

    var body: some View {
        Button(tr("Modifier…", "Edit…")) { router.layeredEditor = LayeredEditorRequest(viewID: view.id) }
        Divider()
        Button(tr("Supprimer la vue", "Delete view"), role: .destructive) {
            if router.currentLayeredID == view.id { router.section = .dashboard }
            store.deleteLayeredView(view.id)
            router.toast = store.undoLabel
        }
    }
}

// MARK: - Graphique

/// Une marque du graphique : un résultat, une semaine.
private struct LayerMark: Identifiable {
    let metric: Metric
    let week: FiscalWeek
    let value: Double
    let index: Double
    /// Valeur tracée (indice, ou valeur réelle pour les aires empilées de même unité).
    let plotted: Double
    var id: String { "\(metric.id)-\(week.start.iso)" }
    var weekKey: String { L10n.weekShort(week) }
}

struct LayeredChartCard: View {
    let view: LayeredView
    let metrics: [Metric]
    let weeks: [FiscalWeek]
    let colors: [UUID: Color]

    @State private var selectedWeek: String?

    private var realStack: Bool { view.style == .stackedAreas && Layering.stacksRealValues(metrics) }

    private var marks: [LayerMark] {
        var series = metrics.map { Layering.series(of: $0, weeks: weeks) }
        if view.style == .stackedAreas {
            // Empilement : seulement les semaines où tous les résultats ont une valeur, sinon les aires se décalent.
            let common = series.map { Set($0.points.map(\.week)) }.reduce(Set(weeks)) { $0.intersection($1) }
            series = series.map { s in
                Layering.Series(metricID: s.metricID, points: s.points.filter { common.contains($0.week) }, base: s.base)
            }
        }
        return zip(metrics, series).flatMap { metric, s in
            s.points.map { p in
                LayerMark(metric: metric, week: p.week, value: p.value, index: p.index, plotted: realStack ? p.value : p.index)
            }
        }
    }

    var body: some View {
        let marks = marks
        let skipped = metrics.filter { Layering.series(of: $0, weeks: weeks).isEmpty }
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Label(view.style.label, systemImage: view.style.symbol)
                    .font(.headline)
                Spacer()
                Text(realStack ? tr("Valeurs réelles empilées", "Stacked real values")
                               : tr("Indice base 100 = première semaine affichée", "Index: first week shown = 100"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            legend
            if marks.isEmpty {
                Text(tr("Aucune valeur sur ces semaines.", "No values over these weeks."))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 280)
            } else {
                chart(marks)
                    .frame(height: 320)
            }
            if !skipped.isEmpty {
                WarningLabel(message: tr("Sans valeur positive sur la période, donc non représenté : ", "No positive value over the period, so not shown: ")
                             + skipped.map(\.name).joined(separator: ", "))
            }
        }
        .card()
    }

    private var legend: some View {
        HStack(spacing: 14) {
            ForEach(Array(metrics.enumerated()), id: \.element.id) { i, metric in
                let base = Layering.series(of: metric, weeks: weeks)
                HStack(spacing: 6) {
                    if view.style == .barsAndLine && i == 0 {
                        RoundedRectangle(cornerRadius: 2).fill(colors[metric.id] ?? .accentColor).frame(width: 10, height: 10)
                    } else {
                        Capsule().fill(colors[metric.id] ?? .accentColor).frame(width: 14, height: 4)
                    }
                    Text(metric.name).font(.callout.weight(.medium)).lineLimit(1)
                    if let first = base.points.first(where: { $0.value == base.base }), !realStack {
                        Text("100 = " + NumberFormat.valueWithUnit(first.value, unit: metric.unit, compact: true))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func chart(_ marks: [LayerMark]) -> some View {
        let names = metrics.map(\.name)
        let palette = metrics.map { colors[$0.id] ?? .accentColor }
        let weekKeys = weeks.map { L10n.weekShort($0) }
        let step = max(1, Int((Double(weekKeys.count) / 8).rounded(.up)))
        let axisKeys = stride(from: 0, to: weekKeys.count, by: step).map { weekKeys[$0] }
        let firstID = metrics.first?.id
        return Chart {
            if !realStack {
                RuleMark(y: .value(tr("Base", "Base"), 100))
                    .foregroundStyle(Color.secondary.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
            ForEach(marks) { m in
                switch view.style {
                case .lines:
                    lineMarks(m)
                case .groupedBars:
                    BarMark(x: .value(tr("Semaine", "Week"), m.weekKey),
                            yStart: .value(tr("Base", "Base"), 100),
                            yEnd: .value(tr("Indice", "Index"), m.plotted))
                        .foregroundStyle(by: .value(tr("Résultat", "Result"), m.metric.name))
                        .position(by: .value(tr("Résultat", "Result"), m.metric.name))
                case .barsAndLine:
                    if m.metric.id == firstID {
                        BarMark(x: .value(tr("Semaine", "Week"), m.weekKey),
                                yStart: .value(tr("Base", "Base"), 100),
                                yEnd: .value(tr("Indice", "Index"), m.plotted))
                            .foregroundStyle(by: .value(tr("Résultat", "Result"), m.metric.name))
                            .opacity(0.55)
                    } else {
                        lineMarks(m)
                    }
                case .stackedAreas:
                    AreaMark(x: .value(tr("Semaine", "Week"), m.weekKey),
                             y: .value(tr("Valeur", "Value"), m.plotted),
                             stacking: .standard)
                        .foregroundStyle(by: .value(tr("Résultat", "Result"), m.metric.name))
                        .opacity(0.8)
                }
            }
            if let selectedWeek {
                RuleMark(x: .value(tr("Semaine", "Week"), selectedWeek))
                    .foregroundStyle(Color.secondary.opacity(0.35))
                    .annotation(position: .top, spacing: 4,
                                overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        tooltip(selectedWeek, marks: marks)
                    }
            }
        }
        .chartYScale(domain: yDomain(marks))
        .chartForegroundStyleScale(domain: names, range: palette)
        .chartLegend(.hidden)
        .chartXScale(domain: weekKeys)
        .chartXAxis {
            AxisMarks(values: axisKeys) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let key = value.as(String.self) {
                        Text(key.components(separatedBy: " ").first ?? key)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let v = value.as(Double.self) { Text(NumberFormat.value(v)) }
                }
            }
        }
        .chartXSelection(value: $selectedWeek)
    }

    /// Axe vertical resserré sur les données (en gardant la base 100) pour bien voir les écarts ;
    /// part de 0 pour les aires empilées.
    private func yDomain(_ marks: [LayerMark]) -> ClosedRange<Double> {
        if view.style == .stackedAreas {
            var totals: [String: Double] = [:]
            for m in marks { totals[m.weekKey, default: 0] += m.plotted }
            let top = totals.values.max() ?? 1
            return 0...(top > 0 ? top * 1.08 : 1)
        }
        let values = marks.map(\.plotted) + [100]
        let lo = values.min() ?? 100
        let hi = values.max() ?? 100
        let pad = max((hi - lo) * 0.12, 2)
        return (lo - pad)...(hi + pad)
    }

    @ChartContentBuilder
    private func lineMarks(_ m: LayerMark) -> some ChartContent {
        LineMark(x: .value(tr("Semaine", "Week"), m.weekKey),
                 y: .value(tr("Indice", "Index"), m.plotted))
            .foregroundStyle(by: .value(tr("Résultat", "Result"), m.metric.name))
            .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
        PointMark(x: .value(tr("Semaine", "Week"), m.weekKey),
                  y: .value(tr("Indice", "Index"), m.plotted))
            .foregroundStyle(by: .value(tr("Résultat", "Result"), m.metric.name))
            .symbolSize(16)
    }

    /// Infobulle : valeurs réelles de chaque résultat pour la semaine survolée.
    private func tooltip(_ weekKey: String, marks: [LayerMark]) -> some View {
        let rows = metrics.compactMap { metric in marks.first { $0.metric.id == metric.id && $0.weekKey == weekKey } }
        return VStack(alignment: .leading, spacing: 4) {
            Text(weekKey).font(.caption.weight(.semibold))
            ForEach(rows) { m in
                HStack(spacing: 6) {
                    Circle().fill(colors[m.metric.id] ?? .accentColor).frame(width: 7, height: 7)
                    Text(m.metric.name).lineLimit(1)
                    Spacer(minLength: 8)
                    Text(NumberFormat.valueWithUnit(m.value, unit: m.metric.unit, compact: true)).fontWeight(.medium)
                    if !realStack {
                        Text(NumberFormat.plain(m.index, maxDecimals: 0)).foregroundStyle(.secondary)
                    }
                }
                .font(.caption)
                .monospacedDigit()
            }
            if rows.isEmpty {
                Text(tr("Aucune valeur", "No value")).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(8)
        .frame(minWidth: 200)
        .background(RoundedRectangle(cornerRadius: 8).fill(.regularMaterial))
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
    }
}

// MARK: - Relations

struct RelationshipsCard: View {
    let metrics: [Metric]
    let weeks: [FiscalWeek]
    let colors: [UUID: Color]

    var body: some View {
        let relations = Layering.relationships(metrics, weeks: weeks)
            .sorted { abs($0.coefficient ?? -2) > abs($1.coefficient ?? -2) }
        let names = Dictionary(uniqueKeysWithValues: metrics.map { ($0.id, $0.name) })
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("Relations entre les résultats", "Relationships between results"))
                .font(.headline)
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                ForEach(relations, id: \.self) { r in
                    GridRow {
                        HStack(spacing: 4) {
                            Circle().fill(colors[r.first] ?? .accentColor).frame(width: 8, height: 8)
                            Text(names[r.first] ?? "").lineLimit(1)
                            Image(systemName: "arrow.left.and.right").font(.caption).foregroundStyle(.secondary)
                            Circle().fill(colors[r.second] ?? .accentColor).frame(width: 8, height: 8)
                            Text(names[r.second] ?? "").lineLimit(1)
                        }
                        .font(.callout.weight(.medium))
                        CorrelationGauge(value: r.coefficient)
                            .frame(width: 120, height: 8)
                        Text(r.coefficient.map { "r = " + (($0 >= 0 ? "+" : "−") + NumberFormat.plain(abs($0), maxDecimals: 2)) } ?? "r = —")
                            .font(.callout.weight(.semibold))
                            .monospacedDigit()
                        Text(Layering.describe(r.coefficient, commonWeeks: r.commonWeeks))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Text(tr("La corrélation (de −1 à +1) indique si deux résultats montent et baissent en même temps sur les semaines affichées. Elle ne prouve pas que l'un cause l'autre.",
                    "Correlation (from −1 to +1) shows whether two results rise and fall together over the weeks shown. It doesn't prove that one causes the other."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .card()
    }
}

/// Jauge −1 … +1 centrée sur 0.
struct CorrelationGauge: View {
    let value: Double?

    var body: some View {
        GeometryReader { geo in
            let half = geo.size.width / 2
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.08))
                if let value {
                    let width = half * abs(value)
                    Capsule()
                        .fill(value >= 0 ? Color.accentColor : Theme.warning)
                        .frame(width: max(width, 2))
                        .offset(x: value >= 0 ? half : half - width)
                }
                Rectangle().fill(Color.secondary.opacity(0.6)).frame(width: 1).offset(x: half)
            }
        }
    }
}

// MARK: - Valeurs

struct LayeredTableCard: View {
    let metrics: [Metric]
    let weeks: [FiscalWeek]
    let colors: [UUID: Color]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("Valeurs par semaine", "Values per week"))
                .font(.headline)
            Grid(alignment: .trailing, horizontalSpacing: 18, verticalSpacing: 6) {
                GridRow {
                    Text(tr("Semaine", "Week")).gridColumnAlignment(.leading)
                    ForEach(metrics) { m in
                        HStack(spacing: 4) {
                            Circle().fill(colors[m.id] ?? .accentColor).frame(width: 7, height: 7)
                            Text(m.name).lineLimit(1)
                        }
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                Divider()
                ForEach(weeks.reversed(), id: \.self) { week in
                    GridRow {
                        Text(L10n.weekShort(week)).foregroundStyle(.secondary)
                        ForEach(metrics) { m in
                            Text(m.entry(for: week.start).map { NumberFormat.valueWithUnit($0.value, unit: m.unit, compact: true) } ?? "—")
                        }
                    }
                    .font(.callout)
                    .monospacedDigit()
                }
            }
        }
        .card()
    }
}

// MARK: - Éditeur

/// Création ou modification d'une vue superposée : nom, type de superposition, résultats (2 à 6).
struct LayeredViewEditor: View {
    @Environment(MetricStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    let viewID: UUID?

    @State private var draft = LayeredView(name: "")
    @State private var loaded = false
    @State private var nameTouched = false
    @State private var saveError: String?

    var body: some View {
        let nameError = Validator.validateLayeredName(draft.name, among: store.layeredViews, excluding: draft.id)
        let countOK = (LayeredView.minMetrics...LayeredView.maxMetrics).contains(draft.metricIDs.count)
        VStack(spacing: 0) {
            Form {
                Section(tr("Vue", "View")) {
                    HStack {
                        TextField(tr("Nom", "Name"), text: $draft.name, prompt: Text(tr("ex. Trafic et ventes", "e.g. Traffic and sales")))
                            .onChange(of: draft.name) { nameTouched = true }
                        if nameTouched { WarningIcon(message: nameError?.message) }
                    }
                    if nameTouched, let nameError { WarningLabel(message: nameError.message) }
                }
                Section(tr("Type de superposition", "Layering type")) {
                    Picker(tr("Type", "Type"), selection: $draft.style) {
                        ForEach(LayerStyle.allCases) { style in
                            Label(style.label, systemImage: style.symbol).tag(style)
                        }
                    }
                    .pickerStyle(.radioGroup)
                    .labelsHidden()
                    Text(draft.style.details)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section {
                    ForEach(store.metrics) { metric in
                        metricRow(metric)
                    }
                } header: {
                    Text(tr("Résultats à superposer (\(draft.metricIDs.count)/\(LayeredView.maxMetrics))",
                            "Results to layer (\(draft.metricIDs.count)/\(LayeredView.maxMetrics))"))
                } footer: {
                    if !countOK {
                        WarningLabel(message: MetrixError.layeredMetricCount.message)
                    } else if draft.style == .barsAndLine, let first = draft.metricIDs.first.flatMap({ store.metric($0) }) {
                        Text(tr("« \(first.name) » est affiché en barres ; « 1er » permet d'en choisir un autre.",
                                "“\(first.name)” is shown as bars; use “1st” to pick another."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .formStyle(.grouped)
            Divider()
            HStack {
                if let saveError { WarningLabel(message: saveError) }
                Spacer()
                Button(tr("Annuler", "Cancel")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(viewID == nil ? tr("Créer la vue", "Create view") : tr("Enregistrer", "Save")) { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(nameError != nil || !countOK)
            }
            .padding(16)
        }
        .frame(width: 520, height: 640)
        .onAppear(perform: load)
    }

    private func metricRow(_ metric: Metric) -> some View {
        let position = draft.metricIDs.firstIndex(of: metric.id)
        let full = draft.metricIDs.count >= LayeredView.maxMetrics
        return HStack(spacing: 8) {
            Toggle(isOn: Binding(get: { position != nil }, set: { on in
                if on { draft.metricIDs.append(metric.id) } else { draft.metricIDs.removeAll { $0 == metric.id } }
            })) {
                HStack(spacing: 6) {
                    Circle().fill(Theme.color(metric.color)).frame(width: 8, height: 8)
                    Text(metric.name).lineLimit(1)
                    Text(metric.unit).font(.caption).foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.checkbox)
            .disabled(position == nil && full)
            Spacer()
            if let position {
                Text("\(position + 1)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                if position > 0 {
                    Button(tr("1er", "1st")) {
                        draft.metricIDs.removeAll { $0 == metric.id }
                        draft.metricIDs.insert(metric.id, at: 0)
                    }
                    .controlSize(.small)
                    .help(tr("Mettre ce résultat en premier (affiché en barres en mode « Barres + courbes »)",
                             "Put this result first (shown as bars in “Bars + lines” mode)"))
                }
            }
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let viewID, let existing = store.layeredView(viewID) {
            draft = existing
            nameTouched = true
        }
    }

    private func save() {
        do {
            if viewID == nil {
                let created = try store.addLayeredView(draft)
                router.section = .layered(created.id)
            } else {
                try store.updateLayeredView(draft)
            }
            dismiss()
        } catch let error as MetrixError {
            saveError = error.message
            nameTouched = true
        } catch {
            saveError = error.localizedDescription
        }
    }
}
#endif
