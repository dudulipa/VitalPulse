import SwiftUI
import XCTest
@testable import VitalPulse

final class BiologicalAgeGaugeMetricsTests: XCTestCase {

    func testAllEightThemesShareTheHeroGeometry() {
        XCTAssertEqual(AppThemeMode.allCases.count, 8)
        for mode in AppThemeMode.allCases {
            let metrics = BiologicalAgeGaugeMetrics.forTheme(mode)
            XCTAssertEqual(metrics, .hero, "\(mode) não pode encolher o arco")
            XCTAssertEqual(metrics.arcDiameter, 242, "\(mode)")
            XCTAssertEqual(metrics.lineWidth, 28, "\(mode)")
            XCTAssertEqual(metrics.startDegrees, 135, "\(mode)")
            XCTAssertEqual(metrics.sweepDegrees, 270, "\(mode)")
        }
    }

    func testHeroKeepsClearCenterAndLabelClearance() {
        let m = BiologicalAgeGaugeMetrics.hero
        XCTAssertEqual(m.outerDiameter, 270)
        XCTAssertGreaterThanOrEqual(m.innerClearDiameter, 195)
        XCTAssertGreaterThanOrEqual(m.labelClearance, 18)
        XCTAssertEqual(m.labelMaxWidth, m.innerClearDiameter - 2 * m.labelClearance)
        // Ferradura simétrica: o fim do arco (135° + 270°) espelha o início em torno das 12h.
        XCTAssertEqual((m.startDegrees + m.sweepDegrees / 2).truncatingRemainder(dividingBy: 360), 270)
        // A caixa útil corta só o vão inferior: cabe o topo inteiro e as pontas da ferradura.
        XCTAssertEqual(m.visibleHeight, m.boxSide / 2 * (1 + sin(.pi / 4)), accuracy: 0.001)
        XCTAssertLessThan(m.visibleHeight, m.boxSide)
    }

    func testIndicatorAngleIsCenteredAndClamped() {
        let m = BiologicalAgeGaugeMetrics.hero
        XCTAssertEqual(m.indicatorAngle(for: 0), 0)
        XCTAssertEqual(m.indicatorAngle(for: -3), -40.5, accuracy: 0.0001)
        XCTAssertEqual(m.indicatorAngle(for: 10), 135)
        XCTAssertEqual(m.indicatorAngle(for: -25), -135)
    }

    func testOpticalSignBalanceStaysInRequestedRange() {
        XCTAssertGreaterThanOrEqual(BiologicalAgeCenterLabel.opticalSignBalance, 0.35)
        XCTAssertLessThanOrEqual(BiologicalAgeCenterLabel.opticalSignBalance, 0.45)
    }
}
