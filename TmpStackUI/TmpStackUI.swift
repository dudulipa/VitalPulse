import XCTest

final class TmpStackUI: XCTestCase {
    private var n = 0
    private let dir = URL(fileURLWithPath: "/tmp/card-shots")
    private let face = XCUIApplication(bundleIdentifier: "com.apple.Carousel")

    private func shot(_ name: String) {
        n += 1
        let base = String(format: "%02d_%@", n, name)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: dir.appendingPathComponent(base + ".png"))
        try? face.debugDescription.write(to: dir.appendingPathComponent(base + ".txt"), atomically: true, encoding: .utf8)
    }

    private func at(_ x: Double, _ y: Double) -> XCUICoordinate {
        face.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
    }

    private func launch(_ theme: String, _ stress: String, _ battery: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-useMockData", "-appTheme", theme, "-watchMockStress", stress, "-watchMockBattery", battery]
        app.launch()
        sleep(4)
        XCUIDevice.shared.press(.home)
        sleep(2)
    }

    func testStack() {
        launch("darkGray", "18", "82")
        face.swipeUp(); sleep(3); shot("stack")
        let edit = face.buttons["Edit"]
        if edit.exists { edit.tap() } else { at(0.5, 0.91).tap() }
        sleep(3); shot("edit")
        at(0.5, 0.43).tap()
        sleep(5); shot("gallery")
        let ours = face.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'VitalPulse' OR label CONTAINS[c] 'Sua bateria'")).firstMatch
        for i in 0..<14 {
            if ours.exists && ours.isHittable { break }
            at(0.5, 0.75).press(forDuration: 0.05, thenDragTo: at(0.5, 0.25)); sleep(1)
            shot("scroll\(i)")
        }
        if ours.exists { ours.tap(); sleep(4); shot("ours") }
        if ours.exists && ours.isHittable { ours.tap(); sleep(3) } else { at(0.5, 0.45).tap(); sleep(3) }
        shot("added")
        XCUIDevice.shared.press(.home); sleep(2)
        for (theme, stress, battery) in [("darkGray", "18", "82"), ("darkGray", "84", "19"), ("californiaSurf", "18", "82"), ("eightBit", "62", "41")] {
            launch(theme, stress, battery)
            face.swipeUp(); sleep(4); shot("pilha_\(theme)_\(stress)")
        }
    }
}
