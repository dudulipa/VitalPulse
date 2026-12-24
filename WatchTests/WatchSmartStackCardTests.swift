import SwiftUI
import UIKit
import XCTest
@testable import VitalPulseWatch

/// Cartão da Pilha Inteligente: estado, arte por humor/tema e desenho no tamanho real.
final class WatchSmartStackCardTests: XCTestCase {
    private let themes = ["darkGray", "eightBit", "pitWall", "solarpunk", "artDeco", "californiaSurf"]
    private let now = Date()

    private func state(battery: Int? = 82, stress: Int? = 18, theme: String? = "darkGray", dayOffset: Int = 0, time: Date? = nil) -> WatchCardState {
        let day = Calendar.current.addingDays(dayOffset, to: now)
        return WatchCardState(batteryLevel: battery, stress: stress, themeRaw: theme, dayKey: DayKey.string(for: day), dataTime: time ?? day)
    }

    func testCharacterFollowsStressAndFallsBackToCoach() {
        XCTAssertEqual(WatchCardArt(state: state(stress: 10), date: now).character, "wt_stress_df_great")
        XCTAssertEqual(WatchCardArt(state: state(stress: 84, theme: "eightBit"), date: now).scene, "wt_stress_bg_px_overload")
        XCTAssertTrue(WatchCardArt(state: state(theme: "eightBit"), date: now).pixel)
        for fallback in [state(stress: nil), state(battery: nil), state(dayOffset: -1)] {
            XCTAssertEqual(WatchCardArt(state: fallback, date: now).character, "wt_coach_df")
        }
        XCTAssertEqual(WatchCardArt(state: nil, date: now).scene, "wt_energy_bg_df")
    }

    func testYesterdayNumbersAreNeverCurrent() {
        XCTAssertTrue(state().isCurrent(at: now))
        XCTAssertFalse(state(dayOffset: -1).isCurrent(at: now))
        XCTAssertFalse(state().isCurrent(at: Calendar.current.addingDays(1, to: now)), "vira atalho à meia-noite")
        var empty = WatchSyncSnapshot.mockSample(for: now)
        empty.hasBiometricData = false
        XCTAssertNil(WatchCardState(snapshot: empty, dataTime: now).batteryLevel)
    }

    func testNewestCopyWinsAndGarbageIsIgnored() throws {
        let old = state(battery: 40, time: now.addingTimeInterval(-600))
        let new = state(battery: 70, time: now)
        let encoder = JSONEncoder()
        let copies = [try encoder.encode(new), nil, Data("lixo".utf8), try encoder.encode(old)]
        XCTAssertEqual(WatchCardStore.newest(copies)?.batteryLevel, 70)
        XCTAssertNil(WatchCardStore.newest([nil, Data()]))
    }

    func testGroupNameMatchesInstallerForAppAndCard() {
        let expected = "group.com.r7x3n9b5w2.vitalpulse.ABCDE12345"
        XCTAssertEqual(WatchCardStore.groupIdentifier(bundleID: "com.r7x3n9b5w2.vitalpulse.ABCDE12345.watchkitapp"), expected)
        XCTAssertEqual(WatchCardStore.groupIdentifier(bundleID: "com.r7x3n9b5w2.vitalpulse.ABCDE12345.watchkitapp.widget"), expected)
    }

    func testCardExtensionIsEmbeddedWithArt() throws {
        let plugIns = try XCTUnwrap(Bundle(for: WatchSyncManager.self).builtInPlugInsURL)
        let card = try XCTUnwrap(Bundle(url: plugIns.appendingPathComponent("VitalPulseWatchWidget.appex")))
        for theme in themes {
            for stress in [10, 40, 60, 90, nil] {
                let art = WatchCardArt(state: state(stress: stress, theme: theme), date: now)
                XCTAssertNotNil(UIImage(named: art.scene, in: card, with: nil), art.scene)
                XCTAssertNotNil(UIImage(named: art.character, in: card, with: nil), art.character)
            }
        }
    }

    /// Desenha o cartão no tamanho da Pilha em 42 mm. Com `WATCH_CARD_SHOTS=<pasta>`, também salva os PNGs.
    @MainActor
    func testCardRendersForEveryThemeAndMood() throws {
        let size = CGSize(width: 176, height: 72.5)
        let folder = ProcessInfo.processInfo.environment["WATCH_CARD_SHOTS"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        if let folder { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        let samples: [(name: String, battery: Int?, stress: Int?)] = [
            ("1", 82, 18), ("2", 64, 40), ("3", 41, 62), ("4", 11, 84), ("5", 100, nil), ("6", nil, nil)
        ]
        for theme in themes {
            for sample in samples {
                let card = state(battery: sample.battery, stress: sample.stress, theme: theme)
                let art = WatchCardArt(state: card, date: now)
                let scene = try XCTUnwrap(art.sceneImage(size: size))
                XCTAssertEqual(scene.size, size, "nunca maior que o cartão")
                XCTAssertNotNil(art.characterImage(size: CGSize(width: 88, height: 69)))

                let renderer = ImageRenderer(content: WatchSmartStackCardView(state: card, date: now)
                    .background(WatchSmartStackCardBackground(state: card, date: now))
                    .frame(width: size.width, height: size.height)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous)))
                renderer.scale = 2
                let image = try XCTUnwrap(renderer.uiImage, "\(theme)/\(sample.name)")
                XCTAssertEqual(image.size.width, size.width, accuracy: 1)
                if let folder { try image.pngData()?.write(to: folder.appendingPathComponent("\(theme)_\(sample.name).png")) }
            }
        }
    }
}
