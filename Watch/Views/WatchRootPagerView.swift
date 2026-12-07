import SwiftUI

/// Três páginas verticais navegadas pela Digital Crown.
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
        }
        .tabViewStyle(.verticalPage)
        .tint(WatchTheme.charge)
    }
}

// MARK: - Componentes comuns

/// Banner discreto e não bloqueante com o horário da última sincronização.
struct WatchSyncBanner: View {
    @EnvironmentObject private var sync: WatchSyncManager
    @ScaledMetric(relativeTo: .caption2) private var dotSize = WatchTheme.Metric.statusDot

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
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
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private var dotColor: Color {
        guard sync.lastSyncedAt != nil else { return WatchTheme.drain }
        return sync.isReachable || sync.isMockMode ? WatchTheme.charge : WatchTheme.textSecondary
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

/// Título de página em estilo dinâmico.
struct WatchPageTitle: View {
    let title: String
    let systemImage: String
    let tint: Color

    var body: some View {
        Label {
            Text(title)
                .font(.headline)
                .foregroundStyle(WatchTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityAddTraits(.isHeader)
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

/// Estado vazio enquanto o primeiro snapshot não chega do iPhone.
struct WatchWaitingForPhoneView: View {
    var body: some View {
        WatchCard {
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.s) {
                Image(systemName: "iphone.radiowaves.left.and.right")
                    .font(.title3)
                    .foregroundStyle(WatchTheme.sleep)
                Text("Aguardando iPhone")
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Abra o VitalPulse no iPhone para enviar os dados do dia.")
                    .font(.footnote)
                    .foregroundStyle(WatchTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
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
