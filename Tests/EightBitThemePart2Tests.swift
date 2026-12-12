import AVFoundation
import Foundation
import SwiftUI
import UIKit
import XCTest
@testable import VitalPulse

final class EightBitThemePart2Tests: XCTestCase {

    // MARK: - 1. Fontes Silkscreen (Regular + Bold) em Phone/Info.plist e Watch/Info.plist

    func testSilkscreenFontsRegisteredInPhoneAndWatchInfoPlists() throws {
        let appBundle = Bundle(for: AppState.self)
        let phoneFonts = appBundle.object(forInfoDictionaryKey: "UIAppFonts") as? [String] ?? []

        XCTAssertTrue(
            phoneFonts.contains("Silkscreen-Regular.ttf"),
            "Silkscreen-Regular.ttf ausente em UIAppFonts do Phone/Info.plist"
        )
        XCTAssertTrue(
            phoneFonts.contains("Silkscreen-Bold.ttf"),
            "Silkscreen-Bold.ttf ausente em UIAppFonts do Phone/Info.plist"
        )

        // Confirma que ambas as fontes estão carregadas no runtime iOS
        XCTAssertTrue(PixelFont.isLoaded(bold: false), "Silkscreen-Regular não carregou no runtime iOS")
        XCTAssertTrue(PixelFont.isLoaded(bold: true), "Silkscreen-Bold não carregou no runtime iOS")

        // Verifica também o Info.plist do Watch embutido em VitalPulse.app/Watch/VitalPulseWatch.app
        let watchPlistURL = appBundle.bundleURL
            .appendingPathComponent("Watch", isDirectory: true)
            .appendingPathComponent("VitalPulseWatch.app", isDirectory: true)
            .appendingPathComponent("Info.plist")
        XCTAssertTrue(
            FileManager.default.fileExists(atPath: watchPlistURL.path),
            "Watch/Info.plist não encontrado no sub-bundle embutido VitalPulseWatch.app"
        )
        let watchDict = try XCTUnwrap(NSDictionary(contentsOf: watchPlistURL) as? [String: Any])
        let watchFonts = watchDict["UIAppFonts"] as? [String] ?? []
        XCTAssertTrue(
            watchFonts.contains("Silkscreen-Regular.ttf"),
            "Silkscreen-Regular.ttf ausente em UIAppFonts do Watch/Info.plist"
        )
        XCTAssertTrue(
            watchFonts.contains("Silkscreen-Bold.ttf"),
            "Silkscreen-Bold.ttf ausente em UIAppFonts do Watch/Info.plist"
        )
    }

    func testEightBitTypographyWeightsAndSteppedChartFlags() {
        let eightBit = ThemePalette.forMode(.eightBit)
        let megaDark = ThemePalette.forMode(.megaDark)

        // Gráficos em degrau (.stepCenter) e barras retas somente no tema 8-Bit
        XCTAssertTrue(eightBit.usesStepChartInterpolation)
        XCTAssertEqual(eightBit.chartBarCornerRadius(default: 6), 0)

        for classic in [AppThemeMode.light, .darkGray, .megaDark] {
            let palette = ThemePalette.forMode(classic)
            XCTAssertFalse(palette.usesStepChartInterpolation)
            XCTAssertEqual(palette.chartBarCornerRadius(default: 6), 6)
        }

        // Apenas títulos grandes usam Bold; números/badges/seletores usam Regular; corpo fica na fonte padrão
        XCTAssertNotEqual(
            Theme.Typography.font(.segmentedControl, for: .eightBit),
            Theme.Typography.font(.segmentedControl, for: megaDark.mode)
        )
        XCTAssertEqual(
            Theme.Typography.font(.body, for: .eightBit),
            Theme.Typography.font(.body, for: megaDark.mode)
        )
        XCTAssertEqual(
            Theme.Typography.font(.subheadline, for: .eightBit),
            Theme.Typography.font(.subheadline, for: megaDark.mode)
        )
    }

    // MARK: - 2. ChiptuneSoundEngine (Desligado por Padrão + Persistência + Síntese PCM)

    @MainActor
    func testChiptuneSoundEngineDefaultsOffAndPersistsToggle() throws {
        let suiteName = "vitalpulse.tests.chiptune.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let engine = ChiptuneSoundEngine(defaults: defaults)
        XCTAssertFalse(engine.isEnabled, "Sons 8-Bit devem iniciar desligados por padrão")

        engine.isEnabled = true
        XCTAssertTrue(defaults.bool(forKey: ChiptuneSoundEngine.defaultsKey))

        let reloaded = ChiptuneSoundEngine(defaults: defaults)
        XCTAssertTrue(reloaded.isEnabled, "Preferência de Sons 8-Bit deve persistir em UserDefaults")

        reloaded.isEnabled = false
        let reloadedOff = ChiptuneSoundEngine(defaults: defaults)
        XCTAssertFalse(reloadedOff.isEnabled)
    }

    func testChiptuneSynthesizerGeneratesValidShortPCMBuffers() {
        for effect in ChiptuneEffect.allCases {
            let buffer = ChiptuneSoundEngine.synthesizeBuffer(for: effect)
            XCTAssertNotNil(buffer, "Falha ao sintetizar buffer PCM para \(effect.rawValue)")
            if let buffer {
                let durationMs = (Double(buffer.frameLength) / buffer.format.sampleRate) * 1000.0
                XCTAssertGreaterThanOrEqual(durationMs, 50.0, "\(effect.rawValue) curto demais")
                XCTAssertLessThanOrEqual(durationMs, 160.0, "\(effect.rawValue) longo demais")
                XCTAssertEqual(buffer.format.channelCount, 1)
            }
        }
    }

    // MARK: - 3. WatchSyncSnapshot — Tema "eightBit", < 32 KB e Retrocompatibilidade decodeIfPresent

    func testWatchSyncSnapshotTransportsEightBitThemeUnderPayloadBudget() throws {
        let snapshot = WatchSyncSnapshot.mockSample(
            for: Date(),
            themeAccentModeRaw: AppThemeMode.eightBit.rawValue
        )

        XCTAssertEqual(snapshot.themeAccentModeRaw, "eightBit")
        XCTAssertTrue(snapshot.isEightBitTheme)

        let data = try snapshot.encodedJSON()
        XCTAssertLessThan(data.count, 32_768, "WatchSyncSnapshot deve ficar estritamente abaixo de 32 KB")

        let decoded = try WatchSyncSnapshot.decode(from: data)
        XCTAssertEqual(decoded.themeAccentModeRaw, "eightBit")
        XCTAssertTrue(decoded.isEightBitTheme)

        // Mutação via applyingTheme
        let reverted = decoded.applyingTheme(AppThemeMode.megaDark.rawValue)
        XCTAssertEqual(reverted.themeAccentModeRaw, "megaDark")
        XCTAssertFalse(reverted.isEightBitTheme)
    }

    func testWatchSyncSnapshotDecodeIfPresentBackwardCompatibilityWithoutThemeField() throws {
        let snapshot = WatchSyncSnapshot.mockSample(
            for: Date(),
            themeAccentModeRaw: AppThemeMode.eightBit.rawValue
        )
        let rawData = try snapshot.encodedJSON()

        // Remove `themeAccentModeRaw` do JSON simulando snapshot gravado por versão antiga
        var jsonObject = try XCTUnwrap(JSONSerialization.jsonObject(with: rawData) as? [String: Any])
        jsonObject.removeValue(forKey: "themeAccentModeRaw")
        let legacyData = try JSONSerialization.data(withJSONObject: jsonObject)

        let decodedLegacy = try WatchSyncSnapshot.decode(from: legacyData)
        XCTAssertNil(decodedLegacy.themeAccentModeRaw)
        XCTAssertFalse(decodedLegacy.isEightBitTheme)
        XCTAssertEqual(decodedLegacy.batteryLevel, snapshot.batteryLevel)
    }
}
