import XCTest
@testable import MetrixatorCore

/// Tableaux personnalisés : création, affectation libre des résultats, suppression annulable, enregistrement.
final class DashboardTests: XCTestCase {
    let today = Day(2026, 11, 9)
    var dir: URL!

    override func setUpWithError() throws {
        L10n.current = .fr
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("metrixator-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    func makeStore(seed: Bool = false) -> MetricStore {
        let d = today
        return MetricStore(fileURL: dir.appendingPathComponent("data.json"), seedWithSampleData: seed, today: { d })
    }

    func testResultCanBelongToSeveralDashboards() throws {
        let store = makeStore()
        let ca = try store.addMetric(Metric(name: "CA"))
        let visits = try store.addMetric(Metric(name: "Visiteurs"))
        let sales = try store.addDashboard(name: "Ventes")
        let team = try store.addDashboard(name: "Équipe")

        store.setMetric(ca.id, inDashboard: sales.id, included: true)
        store.setMetric(visits.id, inDashboard: sales.id, included: true)
        store.setMetric(ca.id, inDashboard: team.id, included: true)
        store.setMetric(ca.id, inDashboard: team.id, included: true) // sans effet : déjà présent

        XCTAssertEqual(store.metrics(inDashboard: sales.id).map(\.name), ["CA", "Visiteurs"])
        XCTAssertEqual(store.metrics(inDashboard: team.id).map(\.name), ["CA"])
        XCTAssertEqual(store.dashboards(containing: ca.id).map(\.name), ["Ventes", "Équipe"])

        store.setMetric(ca.id, inDashboard: sales.id, included: false)
        XCTAssertEqual(store.metrics(inDashboard: sales.id).map(\.name), ["Visiteurs"])
        XCTAssertEqual(store.metrics(inDashboard: team.id).map(\.name), ["CA"])
    }

    func testMainDashboardIsIndependentFromCustomDashboards() throws {
        let store = makeStore()
        var ca = try store.addMetric(Metric(name: "CA"))
        let sales = try store.addDashboard(name: "Ventes", metricIDs: [ca.id])
        ca.showOnDashboard = false
        try store.updateMetric(ca)
        XCTAssertFalse(store.metric(ca.id)!.showOnDashboard)
        XCTAssertEqual(store.metrics(inDashboard: sales.id).map(\.id), [ca.id])
    }

    func testDashboardNamesAreValidated() throws {
        let store = makeStore()
        try store.addDashboard(name: "  Ventes ")
        XCTAssertEqual(store.dashboards.first?.name, "Ventes")
        XCTAssertThrowsError(try store.addDashboard(name: "ventes")) {
            XCTAssertEqual($0 as? MetrixError, .duplicateDashboardName("ventes"))
        }
        XCTAssertThrowsError(try store.addDashboard(name: "   ")) {
            XCTAssertEqual($0 as? MetrixError, .emptyDashboardName)
        }
        XCTAssertThrowsError(try store.addDashboard(name: "Tableau de synthèse"))
        let other = try store.addDashboard(name: "Services")
        XCTAssertThrowsError(try store.renameDashboard(other.id, to: "VENTES"))
        try store.renameDashboard(other.id, to: "Services ") // même nom : accepté
        try store.renameDashboard(other.id, to: "Support")
        XCTAssertEqual(store.dashboards.map(\.name), ["Ventes", "Support"])
    }

    func testDeletingDashboardKeepsResultsAndCanBeUndone() throws {
        let store = makeStore()
        let ca = try store.addMetric(Metric(name: "CA"))
        try store.addEntry(metricID: ca.id, week: Day(2026, 11, 3), value: 100)
        let sales = try store.addDashboard(name: "Ventes", metricIDs: [ca.id])

        store.deleteDashboard(sales.id)
        XCTAssertTrue(store.dashboards.isEmpty)
        XCTAssertEqual(store.metric(ca.id)?.entries.count, 1)
        XCTAssertTrue(store.canUndo)
        store.undo()
        XCTAssertEqual(store.metrics(inDashboard: sales.id).map(\.id), [ca.id])
    }

    func testDeletingResultRemovesItFromDashboardsAndUndoRestoresIt() throws {
        let store = makeStore()
        let ca = try store.addMetric(Metric(name: "CA"))
        let visits = try store.addMetric(Metric(name: "Visiteurs"))
        let sales = try store.addDashboard(name: "Ventes", metricIDs: [ca.id, visits.id])

        store.deleteMetric(ca.id)
        XCTAssertEqual(store.dashboard(sales.id)?.metricIDs, [visits.id])
        store.undo()
        XCTAssertEqual(store.dashboard(sales.id)?.metricIDs, [ca.id, visits.id])
    }

    func testReorderingInsideDashboardAndSidebar() throws {
        let store = makeStore()
        let a = try store.addMetric(Metric(name: "A"))
        let b = try store.addMetric(Metric(name: "B"))
        let c = try store.addMetric(Metric(name: "C"))
        let one = try store.addDashboard(name: "Un", metricIDs: [a.id, b.id, c.id])
        try store.addDashboard(name: "Deux")

        store.moveMetrics(inDashboard: one.id, fromOffsets: IndexSet(integer: 2), toOffset: 0)
        XCTAssertEqual(store.metrics(inDashboard: one.id).map(\.name), ["C", "A", "B"])
        XCTAssertEqual(store.metrics.map(\.name), ["A", "B", "C"]) // l'ordre général ne change pas

        store.moveDashboards(fromOffsets: IndexSet(integer: 1), toOffset: 0)
        XCTAssertEqual(store.dashboards.map(\.name), ["Deux", "Un"])
    }

    func testUnknownAndDuplicateResultsAreIgnored() throws {
        let store = makeStore()
        let a = try store.addMetric(Metric(name: "A"))
        let d = try store.addDashboard(name: "Un", metricIDs: [a.id, UUID(), a.id])
        XCTAssertEqual(d.metricIDs, [a.id])
        store.setMetric(UUID(), inDashboard: d.id, included: true)
        XCTAssertEqual(store.dashboard(d.id)?.metricIDs, [a.id])
    }

    func testDashboardsPersistAcrossLaunches() throws {
        let store = makeStore()
        let a = try store.addMetric(Metric(name: "A"))
        let b = try store.addMetric(Metric(name: "B"))
        try store.addDashboard(name: "Ventes", metricIDs: [b.id, a.id])

        let reopened = makeStore()
        XCTAssertEqual(reopened.dashboards.map(\.name), ["Ventes"])
        XCTAssertEqual(reopened.metrics(inDashboard: reopened.dashboards[0].id).map(\.name), ["B", "A"])
    }

    /// Un fichier enregistré avant l'arrivée des tableaux personnalisés s'ouvre sans perte.
    func testFileWithoutDashboardsStillOpens() throws {
        let store = makeStore()
        let a = try store.addMetric(Metric(name: "A"))
        try store.addEntry(metricID: a.id, week: Day(2026, 11, 3), value: 42)

        let url = dir.appendingPathComponent("data.json")
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        json.removeValue(forKey: "dashboards")
        json["version"] = 1
        try JSONSerialization.data(withJSONObject: json).write(to: url)

        let reopened = makeStore()
        XCTAssertNil(reopened.loadIssue)
        XCTAssertTrue(reopened.dashboards.isEmpty)
        XCTAssertEqual(reopened.metrics.first?.entries.first?.value, 42)
    }

    func testSampleDataHasDashboardsSharingResults() {
        let data = SampleData.make(today: today)
        XCTAssertEqual(data.dashboards.count, 3)
        let known = Set(data.metrics.map(\.id))
        for d in data.dashboards {
            XCTAssertFalse(d.metricIDs.isEmpty)
            XCTAssertTrue(d.metricIDs.allSatisfy(known.contains))
        }
        let all = data.dashboards.flatMap(\.metricIDs)
        XCTAssertGreaterThan(all.count, Set(all).count) // au moins un résultat dans deux tableaux
    }

    func testEraseAllRemovesDashboards() throws {
        let store = makeStore(seed: true)
        XCTAssertEqual(store.dashboards.count, 3)
        store.eraseAll()
        XCTAssertTrue(store.dashboards.isEmpty)
        store.undo()
        XCTAssertEqual(store.dashboards.count, 3)
    }
}
