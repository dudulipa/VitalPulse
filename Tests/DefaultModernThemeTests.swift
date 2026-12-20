import Foundation
import UIKit
import XCTest
@testable import VitalPulse

/// Temas padrão (Claro / Escuro / Mega Escuro): 13 assets modernos, sem pixel art, e 8-Bit intacto.
final class DefaultModernThemeTests: XCTestCase {
    private let defaultModes: [AppThemeMode] = [.light, .darkGray, .megaDark]
    private var appBundle: Bundle { Bundle(for: AppState.self) }

    private var repoURL: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    }

    func testAllThirteenModernAssetsAreBundled() {
        XCTAssertEqual(DefaultModernAsset.allCases.count, 13)
        for asset in DefaultModernAsset.allCases {
            guard let image = UIImage(named: asset.rawValue, in: appBundle, compatibleWith: nil) else {
                XCTFail("'\(asset.rawValue)' ausente em Assets.xcassets/DefaultModernTheme"); continue
            }
            let px = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
            switch asset {
            case .stressCharGreat, .stressCharNormal, .stressCharPayAttention, .stressCharOverload:
                XCTAssertEqual(px, CGSize(width: 512, height: 512), asset.rawValue)
            case .stressFaceLow, .stressFaceNormal, .stressFaceHigh:
                XCTAssertEqual(px, CGSize(width: 128, height: 128), asset.rawValue)
            case .activityCoach:
                XCTAssertEqual(px, CGSize(width: 512, height: 640), asset.rawValue)
            case .stressBgGreat, .stressBgNormal, .stressBgPayAttention, .stressBgOverload:
                XCTAssertEqual(px.width, 1200, asset.rawValue)
                XCTAssertGreaterThan(px.width, px.height, "\(asset.rawValue) deve ser paisagem")
            case .activityBg:
                XCTAssertEqual(px.width, 1200, asset.rawValue)
            }
        }
    }

    func testDefaultThemesRouteToModernAssetsWithSmoothInterpolation() {
        for mode in defaultModes {
            let resolver = ThemeAssetResolver(mode: mode)
            XCTAssertFalse(resolver.usesPixelInterpolation, "\(mode)")
            XCTAssertTrue(resolver.usesDefaultModernAssets, "\(mode)")
            XCTAssertEqual(resolver.stressBackgroundBlurRadius, 1.1, accuracy: 0.001, "\(mode)")
            XCTAssertEqual(resolver.stressCharacterAsset(for: .great), "default_stress_char_great")
            XCTAssertEqual(resolver.stressCharacterAsset(for: .payAttention), "default_stress_char_pay_attention")
            XCTAssertEqual(resolver.stressCharacterAsset(for: .overload), "default_stress_char_overload")
            XCTAssertEqual(resolver.stressFaceAsset(for: .low), "default_stress_face_low")
            XCTAssertEqual(resolver.stressFaceAsset(for: .high), "default_stress_face_high")
            XCTAssertEqual(resolver.stressBackgroundAsset(for: .normal), "default_stress_bg_normal")
            XCTAssertEqual(resolver.activityCoachAsset, "default_activity_coach")
            XCTAssertEqual(resolver.activityBackgroundAsset, "default_activity_bg")
            for zone in StressZone.allCases {
                XCTAssertTrue(resolver.stressCharacterAsset(for: zone).hasPrefix("default_"), "\(mode)/\(zone)")
                XCTAssertTrue(resolver.stressBackgroundAsset(for: zone).hasPrefix("default_"), "\(mode)/\(zone)")
            }
        }
    }

    func testEightBitKeepsOriginalPixelArt() {
        let eightBit = ThemeAssetResolver(mode: .eightBit)
        XCTAssertTrue(eightBit.usesPixelInterpolation)
        XCTAssertFalse(eightBit.usesDefaultModernAssets)
        XCTAssertEqual(eightBit.stressBackgroundBlurRadius, 1.1, accuracy: 0.001)
        XCTAssertEqual(eightBit.stressCharacterAsset(for: .overload), "stress_char_overload")
        XCTAssertEqual(eightBit.stressFaceAsset(for: .normal), "stress_face_normal")
        XCTAssertEqual(eightBit.stressBackgroundAsset(for: .great), "stress_bg_great")
        XCTAssertEqual(eightBit.activityCoachAsset, "activity_coach_avatar")
        XCTAssertEqual(eightBit.activityBackgroundAsset, "activity_gym_bg")
    }

    func testModernWatchAssetsExist() {
        let watch = repoURL.appendingPathComponent("Watch/Assets.xcassets")
        for zone in ["great", "normal", "pay_attention", "overload"] {
            let sprite = watch.appendingPathComponent("WatchThemeSprites/wt_stress_df_\(zone).imageset/wt_stress_df_\(zone).png")
            let bg = watch.appendingPathComponent("WatchThemeBackgrounds/wt_stress_bg_df_\(zone).imageset/wt_stress_bg_df_\(zone).jpg")
            XCTAssertNotNil(UIImage(contentsOfFile: sprite.path), sprite.lastPathComponent)
            XCTAssertNotNil(UIImage(contentsOfFile: bg.path), bg.lastPathComponent)
        }
    }

    func testAppIconsForPhoneAndWatchAre1024() throws {
        let files = [
            "Phone/Assets.xcassets/AppIcon.appiconset/AppIcon-Light.png",
            "Phone/Assets.xcassets/AppIcon.appiconset/AppIcon-Dark.png",
            "Phone/Assets.xcassets/AppIcon.appiconset/AppIcon-Tinted.png",
            "Watch/Assets.xcassets/AppIcon.appiconset/WatchAppIcon-1024.png"
        ]
        for path in files {
            guard let image = UIImage(contentsOfFile: repoURL.appendingPathComponent(path).path) else {
                XCTFail("\(path) ausente"); continue
            }
            XCTAssertEqual(image.size.width * image.scale, 1024, path)
            XCTAssertEqual(image.size.height * image.scale, 1024, path)
        }
        let json = try String(contentsOf: repoURL.appendingPathComponent("Phone/Assets.xcassets/AppIcon.appiconset/Contents.json"), encoding: .utf8)
        XCTAssertTrue(json.contains("\"dark\""))
        XCTAssertTrue(json.contains("\"tinted\""))
    }
}
