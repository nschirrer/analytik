import XCTest
@testable import MetrixatorCore

/// Vues superposées : création, base 100, période affichée, corrélations.
final class LayeredViewTests: XCTestCase {
    let today = Day(2026, 11, 9) // PWK = S6 FY27, semaine du 1er nov. 2026
    let cal = FiscalCalendar.standard
    var dir: URL!

    override func setUpWithError() throws {
        L10n.current = .fr
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("metrixator-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    func makeStore() -> MetricStore {
        let d = today
        return MetricStore(fileURL: dir.appendingPathComponent("data.json"), seedWithSampleData: false, today: { d })
    }

    var pwk: FiscalWeek { cal.previousWeek(today: today) }

    /// Résultat avec une valeur pour chacune des dernières semaines (la plus ancienne en premier).
    func metric(_ name: String, _ values: [Double?], unit: String? = nil, kind: ValueKind = .units) -> Metric {
        let weeks = cal.trailingWeeks(values.count, endingAt: pwk)
        let entries = zip(weeks, values).compactMap { w, v in v.map { Entry(week: w.start, value: $0) } }
        return Metric(name: name, kind: kind, unit: unit, entries: entries)
    }

    func testCreateEditDeleteAndUndo() throws {
        let store = makeStore()
        let a = try store.addMetric(Metric(name: "Visiteurs"))
        let b = try store.addMetric(Metric(name: "CA"))
        let c = try store.addMetric(Metric(name: "Conversion", kind: .percent))

        let view = try store.addLayeredView(LayeredView(name: " Trafic ", metricIDs: [a.id, b.id, a.id], style: .groupedBars))
        XCTAssertEqual(view.name, "Trafic")
        XCTAssertEqual(store.metrics(inLayeredView: view.id).map(\.name), ["Visiteurs", "CA"])

        var edited = view
        edited.metricIDs.append(c.id)
        edited.style = .barsAndLine
        try store.updateLayeredView(edited)
        XCTAssertEqual(store.layeredView(view.id)?.style, .barsAndLine)
        XCTAssertEqual(store.metrics(inLayeredView: view.id).count, 3)

        store.deleteLayeredView(view.id)
        XCTAssertTrue(store.layeredViews.isEmpty)
        XCTAssertEqual(store.metrics.count, 3, "les résultats ne sont pas touchés")
        store.undo()
        XCTAssertEqual(store.layeredView(view.id)?.metricIDs.count, 3)
    }

    func testValidation() throws {
        let store = makeStore()
        let ids = try (1...7).map { try store.addMetric(Metric(name: "R\($0)")).id }
        XCTAssertThrowsError(try store.addLayeredView(LayeredView(name: "Seul", metricIDs: [ids[0]]))) {
            XCTAssertEqual($0 as? MetrixError, .layeredMetricCount)
        }
        XCTAssertThrowsError(try store.addLayeredView(LayeredView(name: "Trop", metricIDs: ids))) {
            XCTAssertEqual($0 as? MetrixError, .layeredMetricCount)
        }
        XCTAssertThrowsError(try store.addLayeredView(LayeredView(name: "  ", metricIDs: Array(ids.prefix(2))))) {
            XCTAssertEqual($0 as? MetrixError, .emptyLayeredName)
        }
        try store.addLayeredView(LayeredView(name: "Trafic", metricIDs: Array(ids.prefix(2))))
        XCTAssertThrowsError(try store.addLayeredView(LayeredView(name: "TRAFIC", metricIDs: Array(ids.prefix(2))))) {
            XCTAssertEqual($0 as? MetrixError, .duplicateLayeredName("TRAFIC"))
        }
        // Le même nom qu'un tableau personnalisé est permis : ce sont deux sections différentes.
        try store.addDashboard(name: "Ventes")
        XCTAssertNoThrow(try store.addLayeredView(LayeredView(name: "Ventes", metricIDs: Array(ids.prefix(2)))))
    }

    func testDeletingResultLeavesViewToComplete() throws {
        let store = makeStore()
        let a = try store.addMetric(Metric(name: "A"))
        let b = try store.addMetric(Metric(name: "B"))
        let view = try store.addLayeredView(LayeredView(name: "AB", metricIDs: [a.id, b.id]))
        store.deleteMetric(b.id)
        XCTAssertEqual(store.layeredView(view.id)?.metricIDs, [a.id])
        store.undo()
        XCTAssertEqual(store.layeredView(view.id)?.metricIDs, [a.id, b.id])
    }

    func testPersistenceAndOldFiles() throws {
        let store = makeStore()
        let a = try store.addMetric(Metric(name: "A"))
        let b = try store.addMetric(Metric(name: "B"))
        try store.addLayeredView(LayeredView(name: "AB", metricIDs: [b.id, a.id], style: .stackedAreas))
        let reopened = makeStore()
        XCTAssertEqual(reopened.layeredViews.first?.style, .stackedAreas)
        XCTAssertEqual(reopened.metrics(inLayeredView: reopened.layeredViews[0].id).map(\.name), ["B", "A"])

        // Fichier enregistré avant les vues superposées.
        let url = dir.appendingPathComponent("data.json")
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        json.removeValue(forKey: "layeredViews")
        try JSONSerialization.data(withJSONObject: json).write(to: url)
        let old = makeStore()
        XCTAssertNil(old.loadIssue)
        XCTAssertTrue(old.layeredViews.isEmpty)
        XCTAssertEqual(old.metrics.count, 2)
    }

    // MARK: Calculs

    func testWeeksFollowToolbarPeriodWithPWKShowingThirteenWeeks() {
        let w = Layering.weeks(for: .pwk, reference: pwk, calendar: cal)
        XCTAssertEqual(w.count, 13)
        XCTAssertEqual(w.last, pwk)
        XCTAssertEqual(Layering.weeks(for: .l4w, reference: pwk, calendar: cal).count, 4)
        XCTAssertEqual(Layering.weeks(for: .qtd, reference: pwk, calendar: cal).count, 6) // S1 à S6 FY27
        XCTAssertEqual(Layering.weeks(for: .ytd, reference: pwk, calendar: cal).count, 6)
        XCTAssertEqual(Layering.caption(for: .pwk, weeks: w), "13 dernières semaines · 13 semaines · S46 FY26 → S6 FY27")
    }

    func testIndexBase100UsesFirstPositiveValue() {
        let m = metric("CA", [nil, 0, 200, 250, 150])
        let s = Layering.series(of: m, weeks: cal.trailingWeeks(5, endingAt: pwk))
        XCTAssertEqual(s.base, 200)
        XCTAssertEqual(s.points.map(\.index), [0, 100, 125, 75])
        XCTAssertEqual(s.points.map(\.value), [0, 200, 250, 150])

        let empty = Layering.series(of: metric("Négatif", [-5, 0]), weeks: cal.trailingWeeks(2, endingAt: pwk))
        XCTAssertNil(empty.base)
        XCTAssertTrue(empty.isEmpty)
    }

    func testStackingUsesRealValuesOnlyForSameUnit() {
        let a = metric("A", [1], unit: "€", kind: .currency)
        let b = metric("B", [1], unit: "€", kind: .currency)
        let c = metric("C", [1], kind: .percent)
        XCTAssertTrue(Layering.stacksRealValues([a, b]))
        XCTAssertFalse(Layering.stacksRealValues([a, c]))
    }

    func testCorrelation() {
        let weeks = cal.trailingWeeks(6, endingAt: pwk)
        let visitors = metric("Visiteurs", [100, 120, 90, 150, 130, 110])
        let sales = metric("Ventes", [10, 12, 9, 15, 13, 11])          // proportionnel : +1
        let waiting = metric("Attente", [30, 24, 33, 15, 21, 27])      // 60 − 0,3 × visiteurs : −1
        let flat = metric("Stable", [5, 5, 5, 5, 5, 5])
        let sparse = metric("Rare", [nil, nil, nil, nil, 3, 4])

        XCTAssertEqual(Layering.relationship(visitors, sales, weeks: weeks).coefficient!, 1, accuracy: 1e-9)
        XCTAssertEqual(Layering.relationship(visitors, waiting, weeks: weeks).coefficient!, -1, accuracy: 1e-9)
        XCTAssertNil(Layering.relationship(visitors, flat, weeks: weeks).coefficient)
        let rare = Layering.relationship(visitors, sparse, weeks: weeks)
        XCTAssertNil(rare.coefficient)
        XCTAssertEqual(rare.commonWeeks, 2)

        XCTAssertEqual(Layering.describe(0.92, commonWeeks: 6), "Évoluent ensemble (relation forte)")
        XCTAssertEqual(Layering.describe(-0.5, commonWeeks: 6), "Évoluent en sens inverse (relation moyenne)")
        XCTAssertEqual(Layering.describe(0.1, commonWeeks: 6), "Pas de lien visible")
        XCTAssertEqual(Layering.describe(nil, commonWeeks: 2), "Pas assez de semaines en commun (2/3)")
        XCTAssertEqual(Layering.relationships([visitors, sales, waiting], weeks: weeks).count, 3)
    }

    func testSampleDataHasLayeredViews() {
        let data = SampleData.make(today: today)
        XCTAssertEqual(data.layeredViews.count, 2)
        for v in data.layeredViews {
            XCTAssertNil(Validator.validateLayeredView(v, among: data.layeredViews))
        }
    }
}
