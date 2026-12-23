import Foundation
import UIKit
import XCTest
@testable import VitalPulse

/// Watch 42mm UI v3 (3 páginas na Digital Crown): contrato do snapshot e catálogo de sprites/cenários do relógio.
/// O resolver de assets vive no alvo do Watch e é testado em `WatchTests/WatchRedesignTests.swift`.
final class WatchRedesignTests: XCTestCase {

    // MARK: - Snapshot: Esforço + SpO2 novos, < 32 KB e retrocompatível

    func testSnapshotCarriesEffortAndSpO2WithinBudget() throws {
        let mock = WatchSyncSnapshot.mockSample(for: Date())
        XCTAssertEqual(mock.dailyStrainPercent, 46)
        XCTAssertEqual(mock.oxygenSaturationPercent, 97)

        for theme in ["light", "darkGray", "megaDark", "eightBit", "pitWall", "solarpunk", "artDeco", "californiaSurf"] {
            let data = try mock.applyingTheme(theme).encodedJSON()
            XCTAssertLessThan(data.count, 32_768, "\(theme): \(data.count) bytes")
            XCTAssertEqual(try WatchSyncSnapshot.decode(from: data).themeAccentModeRaw, theme)
        }

        let roundTrip = try WatchSyncSnapshot.decode(from: mock.encodedJSON())
        XCTAssertEqual(roundTrip, mock)
        XCTAssertEqual(roundTrip.dailyStrainPercent, 46)
        XCTAssertEqual(roundTrip.oxygenSaturationPercent, 97)
    }

    func testSleepDurationKeepsHoursMinutesFormat() {
        XCTAssertEqual(DurationFormatter.formatHoursMinutes(totalMinutes: 452), "7h 32m")
        XCTAssertEqual(DurationFormatter.formatHoursMinutes(totalMinutes: 615), "10h 15m")
        XCTAssertEqual(DurationFormatter.formatHoursMinutes(totalMinutes: 5), "0h 05m")
        let sleep = WatchSyncSnapshot.mockSample(for: Date()).formattedSleepDuration
        XCTAssertNotNil(sleep.range(of: "^[0-9]+h [0-9]{2}m$", options: .regularExpression), sleep)
    }

    func testLegacyPayloadWithoutNewFieldsStillDecodes() throws {
        let legacy = #"{"dayKey":"2026-06-15","batteryLevel":72,"hrvLabel":"VFC (RMSSD)","currentStress":35}"#
        let decoded = try WatchSyncSnapshot.decode(from: Data(legacy.utf8))
        XCTAssertNil(decoded.dailyStrainPercent)
        XCTAssertNil(decoded.oxygenSaturationPercent)
        XCTAssertEqual(decoded.batteryLevel, 72)
        XCTAssertEqual(decoded.currentStress, 35)
        XCTAssertEqual(decoded.hrvLabel, "VFC (RMSSD)")

        let clamped = try WatchSyncSnapshot.decode(from: Data(#"{"dailyStrainPercent":180,"oxygenSaturationPercent":97.44}"#.utf8))
        XCTAssertEqual(clamped.dailyStrainPercent, 100)
        XCTAssertEqual(clamped.oxygenSaturationPercent, 97.4)
    }

    // MARK: - Sprites otimizados em Watch/Assets.xcassets/WatchThemeSprites

    /// `df` = bonecos/cenários modernos dos temas padrão (sem ícones: usam SF Symbols no relógio).
    private static let themePrefixes = ["df", "px", "pw", "sp", "ad", "cs"]
    private static let iconPrefixes = ["px", "pw", "sp", "ad", "cs"]
    private static let zones = ["great", "normal", "pay_attention", "overload"]
    private static let biomarkers = ["respiration", "nocturnal_hr", "hrv", "wrist_temp", "sleep", "spo2", "battery", "effort"]

    private var catalogURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Watch/Assets.xcassets/WatchThemeSprites", isDirectory: true)
    }

    /// `width: nil` = recorte justo do boneco: a largura varia com a pose, só a altura é fixa.
    private func assertSprite(_ name: String, width: CGFloat?, height: ClosedRange<CGFloat>, file: StaticString = #filePath, line: UInt = #line) {
        let set = catalogURL.appendingPathComponent("\(name).imageset", isDirectory: true)
        XCTAssertTrue(FileManager.default.fileExists(atPath: set.appendingPathComponent("Contents.json").path), "\(name): Contents.json", file: file, line: line)
        guard let image = UIImage(contentsOfFile: set.appendingPathComponent("\(name).png").path) else {
            return XCTFail("\(name).png ausente ou ilegível", file: file, line: line)
        }
        if let width {
            XCTAssertEqual(image.size.width * image.scale, width, "\(name) largura", file: file, line: line)
        }
        XCTAssertTrue(height.contains(image.size.height * image.scale), "\(name) altura: \(image.size.height * image.scale)", file: file, line: line)
    }

    /// 8-bit usa escala inteira do pixel art original (235–240 px); os demais têm 288 px.
    func testAllMascotsExistAtFullBleedHeight() {
        for prefix in Self.themePrefixes {
            for zone in Self.zones {
                assertSprite("wt_stress_\(prefix)_\(zone)", width: nil, height: prefix == "px" ? 235...240 : 288...288)
            }
            assertSprite("wt_coach_\(prefix)", width: nil, height: 440...440)
        }
    }

    func testAllBiomarkerIconsExistAt64px() {
        for prefix in Self.iconPrefixes {
            for key in Self.biomarkers {
                assertSprite("wt_icon_\(prefix)_\(key)", width: 64, height: 64...64)
            }
        }
    }

    func testCatalogHoldsOnlyExpectedSprites() throws {
        let entries = try FileManager.default.contentsOfDirectory(atPath: catalogURL.path)
            .filter { $0.hasSuffix(".imageset") }
        XCTAssertEqual(entries.count, Self.themePrefixes.count * (Self.zones.count + 1) + Self.iconPrefixes.count * Self.biomarkers.count)
    }

    // MARK: - Cenários de Stress e Energia otimizados em Watch/Assets.xcassets/WatchThemeBackgrounds

    func testBackgroundsExistAt500x360ForEveryThemeBatch() throws {
        let root = catalogURL.deletingLastPathComponent().appendingPathComponent("WatchThemeBackgrounds", isDirectory: true)
        for prefix in Self.themePrefixes {
            for name in Self.zones.map({ "wt_stress_bg_\(prefix)_\($0)" }) + ["wt_energy_bg_\(prefix)"] {
                let set = root.appendingPathComponent("\(name).imageset", isDirectory: true)
                XCTAssertTrue(FileManager.default.fileExists(atPath: set.appendingPathComponent("Contents.json").path), name)
                let file = set.appendingPathComponent("\(name).jpg")
                guard let image = UIImage(contentsOfFile: file.path) else {
                    XCTFail("\(name).jpg ausente ou ilegível"); continue
                }
                XCTAssertEqual(image.size.width * image.scale, 500, name)
                XCTAssertEqual(image.size.height * image.scale, 360, name)
                let bytes = try FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int ?? .max
                XCTAssertLessThan(bytes, 60_000, "\(name): bundle do Watch enxuto")
            }
        }
        let entries = try FileManager.default.contentsOfDirectory(atPath: root.path).filter { $0.hasSuffix(".imageset") }
        XCTAssertEqual(entries.count, Self.themePrefixes.count * (Self.zones.count + 1))
    }
}
