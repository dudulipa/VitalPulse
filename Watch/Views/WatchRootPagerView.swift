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

// MARK: - Componentes comuns

/// Banner discreto e não bloqueante com o tempo desde a última sincronização.
/// Com o iPhone fora de alcance mostra o selo de cache, mantendo todos os cards visíveis.
struct WatchSyncBanner: View {
    @EnvironmentObject private var sync: WatchSyncManager
    @ScaledMetric(relativeTo: .caption2) private var dotSize = WatchTheme.Metric.statusDot

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.xxs) {
                HStack(alignment: .firstTextBaseline, spacing: WatchTheme.Spacing.xs) {
                    Circle()
                        .fill(dotColor)
                        .frame(width: dotSize, height: dotSize)
                    Text(WatchSyncStatusFormatter.bannerText(lastSyncedAt: sync.lastSyncedAt, now: context.date))
                        .font(.caption2)
                        .foregroundStyle(WatchTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if sync.snapshot?.isMock == true {
                        Text("Demo")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(WatchTheme.drain)
                            .fixedSize()
                    }
                }
                if showsOfflineBadge {
                    Label {
                        Text("iPhone fora de alcance")
                            .font(.caption2.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "iphone.slash")
                            .font(.caption2)
                    }
                    .foregroundStyle(WatchTheme.drain)
                    .accessibilityIdentifier("watch.banner.offline")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    /// Só faz sentido com dados em cache: sem snapshot a tela de espera já explica o estado.
    private var showsOfflineBadge: Bool {
        sync.snapshot != nil && sync.lastSyncedAt != nil && sync.isPhoneOffline
    }

    private var dotColor: Color {
        guard sync.lastSyncedAt != nil else { return WatchTheme.drain }
        return sync.isPhoneOffline ? WatchTheme.drain : WatchTheme.charge
    }
}

/// Cartão grafite com padding escalável (sem altura fixa).
struct WatchCard<Content: View>: View {
    @ScaledMetric(relativeTo: .body) private var padding = WatchTheme.Metric.cardPadding
    private let fill: Color
    private let content: Content

    init(fill: Color = WatchTheme.surface, @ViewBuilder content: () -> Content) {
        self.fill = fill
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: WatchTheme.Radius.card, style: .continuous)
                    .fill(fill)
            )
    }
}

/// Título de página em estilo dinâmico (ícone + texto; empilha em telas estreitas / Dynamic Type grande).
struct WatchPageTitle: View {
    let title: String
    let systemImage: String
    let tint: Color

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: WatchTheme.Spacing.s) {
                icon
                titleText.fixedSize()
            }
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.xxs) {
                icon
                titleText.fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var icon: some View {
        Image(systemName: systemImage)
            .font(.headline)
            .foregroundStyle(tint)
    }

    private var titleText: some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(WatchTheme.textPrimary)
    }
}

/// Pílula compacta (confiança, status do radar).
struct WatchPill: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(tint)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, WatchTheme.Spacing.m)
            .padding(.vertical, WatchTheme.Spacing.xxs)
            .background(
                Capsule(style: .continuous)
                    .fill(tint.opacity(0.18))
            )
    }
}

/// Estado de borda "Aguardando 1º Sync": instruções claras + "Sincronizar Agora".
struct WatchWaitingForPhoneView: View {
    @EnvironmentObject private var sync: WatchSyncManager

    var body: some View {
        VStack(alignment: .leading, spacing: WatchTheme.Spacing.m) {
            WatchCard {
                VStack(alignment: .leading, spacing: WatchTheme.Spacing.s) {
                    Image(systemName: "iphone.radiowaves.left.and.right")
                        .font(.title3)
                        .foregroundStyle(WatchTheme.sleep)
                    Text("Aguardando 1º sync")
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Abra o VitalPulse no iPhone para sincronizar os dados do Apple Saúde com o relógio.")
                        .font(.footnote)
                        .foregroundStyle(WatchTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("watch.state.waiting")

            WatchSyncNowButton()
        }
    }
}

/// Botão "Sincronizar Agora" com status do último pedido ao iPhone.
struct WatchSyncNowButton: View {
    @EnvironmentObject private var sync: WatchSyncManager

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
                    }
                    Text("Sincronizar Agora")
                        .font(.footnote.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, minHeight: WatchTheme.Metric.minTapTarget)
                .foregroundStyle(WatchTheme.background)
            }
            .buttonStyle(.borderedProminent)
            .tint(WatchTheme.charge.opacity(0.85))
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
    /// `-watchScrollTo <radar|hooper|save>`: rola a página até a seção indicada.
    static let scrollAnchor: String? = {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-useMockData"),
              let index = args.firstIndex(of: "-watchScrollTo"),
              args.index(after: index) < args.endIndex else { return nil }
        return args[args.index(after: index)].lowercased()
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
