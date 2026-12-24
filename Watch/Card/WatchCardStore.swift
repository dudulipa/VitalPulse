import Foundation
import Security
import WidgetKit

/// O pouco que o cartão da Pilha Inteligente precisa saber.
struct WatchCardState: Codable, Equatable, Sendable {
    /// `nil` sem dado biométrico no dia.
    var batteryLevel: Int?
    var stress: Int?
    var themeRaw: String?
    var dayKey: String
    /// Hora em que o iPhone calculou os números.
    var dataTime: Date

    /// Número de ontem não aparece como se fosse de hoje: o cartão vira só o atalho do app.
    func isCurrent(at date: Date) -> Bool {
        batteryLevel != nil && dayKey == DayKey.string(for: date)
    }
}

extension WatchCardState {
    init(snapshot: WatchSyncSnapshot, dataTime: Date) {
        self.init(
            batteryLevel: snapshot.hasBiometricData ? snapshot.batteryLevel : nil,
            stress: snapshot.currentStress,
            themeRaw: snapshot.themeAccentModeRaw,
            dayKey: snapshot.dayKey,
            dataTime: dataTime
        )
    }
}

/// Leva o estado do app do relógio para a extensão do cartão, que é outro processo com outra pasta.
///
/// Usa os dois caminhos que a assinatura com conta gratuita pode liberar: o App Group que o WatchBridge cria
/// (`group.<id do app do iPhone>`) e o Keychain do time. Sem nenhum dos dois, o cartão segue como atalho.
enum WatchCardStore {
    static let kind = "VitalPulseSmartStackCard"
    private static let account = "watch-smart-stack-card"

    /// O instalador acrescenta o time ao bundle ID, então o nome do grupo só é conhecido em execução.
    static func groupIdentifier(bundleID: String) -> String {
        "group." + (bundleID.components(separatedBy: ".watchkitapp").first ?? bundleID)
    }

    static var groupFileURL: URL? {
        guard let bundleID = Bundle.main.bundleIdentifier else { return nil }
        return FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: groupIdentifier(bundleID: bundleID))?
            .appendingPathComponent("watch-card.json")
    }

    static func save(_ state: WatchCardState) {
        guard state != load(), let data = try? JSONEncoder().encode(state) else { return }
        // Falha aqui é esperada quando a assinatura não libera aquele caminho; o outro cobre.
        if let url = groupFileURL { try? data.write(to: url, options: .atomic) }
        SecItemDelete(keychainQuery as CFDictionary)
        var item = keychainQuery
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
    }

    static func load() -> WatchCardState? {
        let group = groupFileURL.flatMap { try? Data(contentsOf: $0) }
        return newest([group, keychainData()])
    }

    static func newest(_ candidates: [Data?]) -> WatchCardState? {
        candidates
            .compactMap { $0.flatMap { try? JSONDecoder().decode(WatchCardState.self, from: $0) } }
            .max { $0.dataTime < $1.dataTime }
    }

    /// Sem `kSecAttrAccessGroup`: grava no grupo padrão da assinatura e lê de todos os que ela permite.
    private static var keychainQuery: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: kind, kSecAttrAccount as String: account]
    }

    private static func keychainData() -> Data? {
        var query = keychainQuery
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }
}
