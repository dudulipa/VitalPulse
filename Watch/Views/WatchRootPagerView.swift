import SwiftUI

/// Quatro páginas verticais navegadas pela Digital Crown (Bateria, Vitals, Stress, Check-in).
struct WatchRootPagerView: View {
    @EnvironmentObject private var sync: WatchSyncManager
    @State private var selection: WatchPage

    init(initialPage: WatchPage) {
        _selection = State(initialValue: initialPage)
    }

    var body: some View {
        TabView(selection: $selection) {
            WatchBatteryPageView()
                .tag(WatchPage.battery)
            WatchVitalsRadarPageView()
                .tag(WatchPage.vitals)
            WatchStressPageView()
                .tag(WatchPage.stress)
            WatchQuickCheckInPageView()
                .tag(WatchPage.checkin)
        }
        .tabViewStyle(.verticalPage)
        .tint(WatchTheme.charge)
    }
}

// MARK: - Componentes comuns (Apple Vitals + Bevel, otimizados para 42mm)

/// Micro-indicador discreto exibido no topo APENAS quando o iPhone está fora de alcance
/// (mantendo todos os cards em cache visíveis sem roubar espaço em uso normal).
struct WatchOfflineMicroBadge: View {
    @EnvironmentObject private var sync: WatchSyncManager

    var body: some View {
        if showsOfflineBadge {
            HStack(spacing: WatchTheme.Spacing.xs) {
                Image(systemName: "iphone.slash")
                    .font(.caption2.weight(.semibold))
                    .symbolRenderingMode(.hierarchical)
                Text("Offline")
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(WatchTheme.drain)
            .padding(.horizontal, WatchTheme.Spacing.m)
            .padding(.vertical, 3)
            .background(
                Capsule(style: .continuous)
                    .fill(WatchTheme.drain.opacity(0.16))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(WatchTheme.drain.opacity(0.35), lineWidth: WatchTheme.glassStrokeWidth)
            )
            .accessibilityLabel("iPhone fora de alcance, exibindo último dado sincronizado")
            .accessibilityIdentifier("watch.banner.offline")
        }
    }

    private var showsOfflineBadge: Bool {
        sync.snapshot != nil && sync.lastSyncedAt != nil && sync.isPhoneOffline
    }
}

/// Rodapé sutil no final da rolagem com o tempo desde o último sync e botão compacto opcional.
struct WatchSyncFooter: View {
    @EnvironmentObject private var sync: WatchSyncManager
    var showRefreshButton: Bool = false
    @ScaledMetric(relativeTo: .caption2) private var dotSize = WatchTheme.Metric.statusDot

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.xs) {
                HStack(alignment: .center, spacing: WatchTheme.Spacing.s) {
                    HStack(alignment: .center, spacing: WatchTheme.Spacing.xs) {
                        Circle()
                            .fill(dotColor)
                            .frame(width: dotSize, height: dotSize)
                        Text(statusText(now: context.date))
                            .font(.caption2)
                            .foregroundStyle(WatchTheme.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if showRefreshButton {
                        Button {
                            sync.requestSyncFromPhone()
                        } label: {
                            Group {
                                if sync.syncState == .syncing {
                                    ProgressView()
                                        .scaleEffect(0.75)
                                } else {
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                        .font(.caption2.weight(.semibold))
                                        .symbolRenderingMode(.hierarchical)
                                }
                            }
                            .foregroundStyle(WatchTheme.textSecondary)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(WatchTheme.glassFill))
                            .overlay(Circle().strokeBorder(WatchTheme.glassStroke, lineWidth: WatchTheme.glassStrokeWidth))
                        }
                        .buttonStyle(.plain)
                        .disabled(sync.syncState == .syncing)
                        .accessibilityLabel("Sincronizar agora")
                    }
                }

                if sync.snapshot?.isMock == true {
                    Text("Modo Demo")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(WatchTheme.drain.opacity(0.8))
                }

                if showRefreshButton, let message = sync.syncState.message, sync.syncState != .syncing {
                    Text(message)
                        .font(.caption2)
                        .foregroundStyle(sync.syncState == .success ? WatchTheme.charge : WatchTheme.drain)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, WatchTheme.Spacing.xs)
        }
        .accessibilityElement(children: .combine)
    }

    private func statusText(now: Date) -> String {
        WatchSyncStatusFormatter
            .bannerText(lastSyncedAt: sync.lastSyncedAt, now: now)
            .replacingOccurrences(of: "Atualizado", with: "Sincronizado")
    }

    private var dotColor: Color {
        guard sync.lastSyncedAt != nil else { return WatchTheme.drain }
        return sync.isPhoneOffline ? WatchTheme.drain : WatchTheme.charge
    }
}

/// Cartão translúcido (Glass Card) com borda fina de 0.75pt e padding escalável (sem altura fixa).
struct WatchCard<Content: View>: View {
    @ScaledMetric(relativeTo: .body) private var padding = WatchTheme.Metric.cardPadding
    private let tint: Color?
    private let cornerRadius: CGFloat
    private let isSelected: Bool
    private let content: Content

    init(
        tint: Color? = nil,
        cornerRadius: CGFloat = WatchTheme.Radius.card,
        isSelected: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.tint = tint
        self.cornerRadius = cornerRadius
        self.isSelected = isSelected
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .watchGlassCard(tint: tint, cornerRadius: cornerRadius, isSelected: isSelected)
    }
}

/// Pílula translúcida compacta (confiança, status do radar, zona de stress).
struct WatchPill: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(tint)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, WatchTheme.Spacing.m)
            .padding(.vertical, 3)
            .background(
                Capsule(style: .continuous)
                    .fill(tint.opacity(0.18))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(tint.opacity(0.32), lineWidth: WatchTheme.glassStrokeWidth)
            )
    }
}

/// Estado de borda "Aguardando 1º Sync": instruções claras + botão translúcido "Sincronizar Agora".
struct WatchWaitingForPhoneView: View {
    @EnvironmentObject private var sync: WatchSyncManager

    var body: some View {
        VStack(alignment: .leading, spacing: WatchTheme.Spacing.m) {
            WatchCard(tint: WatchTheme.sleep) {
                VStack(alignment: .leading, spacing: WatchTheme.Spacing.s) {
                    Image(systemName: "iphone.radiowaves.left.and.right")
                        .font(.title3)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(WatchTheme.sleep)
                    Text("Aguardando 1º sync")
                        .font(.headline)
                        .foregroundStyle(WatchTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Abra o VitalPulse no iPhone para sincronizar os dados do Apple Saúde com o relógio.")
                        .font(.caption2)
                        .foregroundStyle(WatchTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("watch.state.waiting")

            WatchSyncNowButton(tint: WatchTheme.sleep)
        }
    }
}

/// Botão em cápsula translúcida com tint suave "Sincronizar Agora".
struct WatchSyncNowButton: View {
    @EnvironmentObject private var sync: WatchSyncManager
    var tint: Color = WatchTheme.sleep

    var body: some View {
        VStack(alignment: .leading, spacing: WatchTheme.Spacing.xs) {
            Button {
                sync.requestSyncFromPhone()
            } label: {
                HStack(spacing: WatchTheme.Spacing.s) {
                    if sync.syncState == .syncing {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.footnote.weight(.semibold))
                            .symbolRenderingMode(.hierarchical)
                    }
                    Text("Sincronizar Agora")
                        .font(.footnote.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(WatchTheme.textPrimary)
                .frame(maxWidth: .infinity, minHeight: WatchTheme.Metric.minTapTarget)
                .background(
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [tint.opacity(0.32), tint.opacity(0.16)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(tint.opacity(0.50), lineWidth: WatchTheme.glassStrokeWidth)
                )
            }
            .buttonStyle(.plain)
            .disabled(sync.syncState == .syncing)
            .accessibilityIdentifier("watch.button.syncNow")

            if let message = sync.syncState.message, sync.syncState != .syncing {
                Text(message)
                    .font(.caption2)
                    .foregroundStyle(sync.syncState == .success ? WatchTheme.charge : WatchTheme.drain)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Opções de lançamento usadas só nos screenshots do CI (`-useMockData`).
enum WatchLaunchOptions {
    /// `-watchScrollTo <factors|radar|hooper|save>`: rola a página até a seção indicada.
    static let scrollAnchor: String? = {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-useMockData"),
              let index = args.firstIndex(of: "-watchScrollTo"),
              args.index(after: index) < args.endIndex else { return nil }
        return args[args.index(after: index)].lowercased()
    }()

    /// `-watchMockEmptyStress`: força estado vazio de blocos no gráfico de Stress (apenas `-useMockData`).
    static let mockEmptyStress: Bool = {
        let args = ProcessInfo.processInfo.arguments
        return args.contains("-useMockData") && args.contains("-watchMockEmptyStress")
    }()
}

enum WatchFormat {
    static func clock(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    static func integer(_ value: Double?, unit: String) -> String {
        guard let value else { return "--" }
        return "\(Int(value.rounded())) \(unit)"
    }

    static func integer(_ value: Int?) -> String {
        value.map(String.init) ?? "--"
    }
}
