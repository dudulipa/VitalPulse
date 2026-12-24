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
        let add = face.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'add' OR identifier CONTAINS[c] 'add' OR label == 'plus'")).firstMatch
        if add.exists { add.tap() } else { at(0.14, 0.12).tap() }
        sleep(4); shot("gallery")
        let ours = face.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'VitalPulse'")).firstMatch
        for i in 0..<10 where !(ours.exists && ours.isHittable) {
            face.swipeUp(); sleep(1)
            if i % 4 == 0 { shot("scroll") }
        }
        shot("found")
        if ours.exists { ours.tap(); sleep(4); shot("ours") }
        // Se abriu a lista do app, o primeiro cartão é o único.
        let again = face.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'VitalPulse' OR label CONTAINS[c] 'Bateria'")).firstMatch
        if again.exists && again.isHittable { again.tap(); sleep(3); shot("added") }
        XCUIDevice.shared.press(.home); sleep(2)
        for (theme, stress, battery) in [("darkGray", "18", "82"), ("darkGray", "84", "19"), ("californiaSurf", "18", "82"), ("eightBit", "62", "41")] {
            launch(theme, stress, battery)
            face.swipeUp(); sleep(4); shot("pilha_\(theme)_\(stress)")
        }
    }
}
