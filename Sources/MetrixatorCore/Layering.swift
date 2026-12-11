import Foundation

/// Calculs des vues superposées : semaines affichées, indices base 100, valeurs empilées et corrélations.
/// Aucune progression Y/Y ni d'une semaine sur l'autre : seule la relation entre les résultats compte.
public enum Layering {
    /// Nombre de semaines montrées quand la période choisie est PWK (une seule semaine ne montre aucune relation).
    public static let pwkSpan = 13

    /// Semaines affichées pour la période de la barre d'outils, jusqu'à la semaine de référence incluse.
    /// PWK : les 13 semaines qui se terminent par la semaine de référence.
    public static func weeks(for kind: PeriodKind, reference ref: FiscalWeek, calendar cal: FiscalCalendar) -> [FiscalWeek] {
        kind == .pwk ? cal.trailingWeeks(pwkSpan, endingAt: ref) : Analytics.weeks(for: kind, reference: ref, calendar: cal)
    }

    /// Légende de la période affichée, ex. « 13 semaines · S50 FY26 → S10 FY27 ».
    public static func caption(for kind: PeriodKind, weeks: [FiscalWeek]) -> String {
        guard let first = weeks.first, let last = weeks.last else { return "" }
        let count = L10n.tr("\(weeks.count) semaine\(weeks.count > 1 ? "s" : "")", "\(weeks.count) week\(weeks.count > 1 ? "s" : "")")
        let span = first == last ? L10n.weekShort(first) : "\(L10n.weekShort(first)) → \(L10n.weekShort(last))"
        let title = kind == .pwk ? L10n.tr("\(pwkSpan) dernières semaines", "Last \(pwkSpan) weeks") : kind.label
        return "\(title) · \(count) · \(span)"
    }

    public struct Point: Hashable, Sendable {
        public let week: FiscalWeek
        public let value: Double
        /// Valeur ramenée à la base 100 (première semaine affichée avec une valeur = 100).
        public let index: Double
    }

    public struct Series: Hashable, Sendable {
        public let metricID: UUID
        /// Points des semaines qui ont une valeur.
        public let points: [Point]
        /// Valeur de référence (= 100) ; `nil` si le résultat ne peut pas être indexé (aucune valeur positive).
        public let base: Double?
        public var isEmpty: Bool { points.isEmpty }

        public init(metricID: UUID, points: [Point], base: Double?) {
            self.metricID = metricID
            self.points = points
            self.base = base
        }
    }

    /// Série base 100 d'un résultat sur les semaines données.
    /// La base est la première valeur strictement positive : un indice n'a pas de sens sur une base nulle ou négative.
    public static func series(of metric: Metric, weeks: [FiscalWeek]) -> Series {
        let values: [(FiscalWeek, Double)] = weeks.compactMap { w in metric.entry(for: w.start).map { (w, $0.value) } }
        guard let base = values.first(where: { $0.1 > 0 })?.1 else {
            return Series(metricID: metric.id, points: [], base: nil)
        }
        return Series(metricID: metric.id, points: values.map { Point(week: $0.0, value: $0.1, index: $0.1 / base * 100) }, base: base)
    }

    /// Les aires empilées utilisent les valeurs réelles si tous les résultats ont la même unité, sinon les indices.
    public static func stacksRealValues(_ metrics: [Metric]) -> Bool {
        guard let first = metrics.first else { return false }
        return metrics.allSatisfy { $0.unit == first.unit && $0.kind == first.kind }
    }

    // MARK: Corrélation

    public struct Relationship: Hashable, Sendable {
        public let first: UUID
        public let second: UUID
        /// Coefficient de corrélation de Pearson (−1…+1) ; `nil` si moins de `minWeeks` semaines communes.
        public let coefficient: Double?
        /// Semaines où les deux résultats ont une valeur.
        public let commonWeeks: Int
    }

    public static let minWeeks = 3

    /// Corrélation de Pearson entre deux résultats sur les semaines où les deux ont une valeur.
    public static func relationship(_ a: Metric, _ b: Metric, weeks: [FiscalWeek]) -> Relationship {
        var xs: [Double] = []
        var ys: [Double] = []
        for w in weeks {
            if let x = a.entry(for: w.start)?.value, let y = b.entry(for: w.start)?.value {
                xs.append(x)
                ys.append(y)
            }
        }
        return Relationship(first: a.id, second: b.id,
                            coefficient: xs.count >= minWeeks ? pearson(xs, ys) : nil, commonWeeks: xs.count)
    }

    /// Toutes les paires de résultats, dans l'ordre de la vue.
    public static func relationships(_ metrics: [Metric], weeks: [FiscalWeek]) -> [Relationship] {
        var result: [Relationship] = []
        for i in metrics.indices {
            for j in metrics.indices where j > i {
                result.append(relationship(metrics[i], metrics[j], weeks: weeks))
            }
        }
        return result
    }

    static func pearson(_ xs: [Double], _ ys: [Double]) -> Double? {
        let n = Double(xs.count)
        let mx = xs.reduce(0, +) / n
        let my = ys.reduce(0, +) / n
        var sxy = 0.0, sxx = 0.0, syy = 0.0
        for (x, y) in zip(xs, ys) {
            sxy += (x - mx) * (y - my)
            sxx += (x - mx) * (x - mx)
            syy += (y - my) * (y - my)
        }
        // Un résultat constant ne varie pas : aucune relation mesurable.
        guard sxx > 0, syy > 0 else { return nil }
        return max(-1, min(1, sxy / (sxx * syy).squareRoot()))
    }

    /// Force de la relation, en mots.
    public enum Strength: Int, Comparable, Sendable {
        case none, weak, moderate, strong
        public static func < (a: Strength, b: Strength) -> Bool { a.rawValue < b.rawValue }

        public init(_ r: Double) {
            switch abs(r) {
            case 0.7...: self = .strong
            case 0.4..<0.7: self = .moderate
            case 0.2..<0.4: self = .weak
            default: self = .none
            }
        }
    }

    /// Phrase courte, ex. « Évoluent ensemble (forte) ».
    public static func describe(_ r: Double?, commonWeeks: Int) -> String {
        guard let r else {
            return commonWeeks < minWeeks
                ? L10n.tr("Pas assez de semaines en commun (\(commonWeeks)/\(minWeeks))", "Not enough weeks in common (\(commonWeeks)/\(minWeeks))")
                : L10n.tr("Un des résultats ne varie pas", "One of the results doesn't vary")
        }
        let strength = Strength(r)
        if strength == .none { return L10n.tr("Pas de lien visible", "No visible link") }
        let level: String
        switch strength {
        case .strong: level = L10n.tr("forte", "strong")
        case .moderate: level = L10n.tr("moyenne", "moderate")
        default: level = L10n.tr("faible", "weak")
        }
        return r > 0
            ? L10n.tr("Évoluent ensemble (relation \(level))", "Move together (\(level) link)")
            : L10n.tr("Évoluent en sens inverse (relation \(level))", "Move in opposite directions (\(level) link)")
    }
}
