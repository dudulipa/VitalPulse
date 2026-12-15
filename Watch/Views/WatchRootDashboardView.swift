import SwiftUI

/// Rotas tipadas do único `NavigationStack` do Apple Watch.
enum WatchDestination: Hashable {
    case batteryDetail
    case stressDetail
    case metricHistory(String)
    case radarDetail
    case quickCheckIn
}

/// Tela inicial do VitalPulseWatch: 5 páginas full-screen na Digital Crown (`.verticalPage`).
/// 1. Hero de Energia (Bateria + Esforço + Sono) · 2. Palco do Mascote de Stress (com cenário do tema) ·
/// 3–4. Monitor de Saúde (3 + 3 cards com mini-barras) · 5. Tendência 24h + Atualizar / Check-in.
/// Sem botões flutuantes no topo: só a hora do sistema e o título curto da página.
struct WatchRootDashboardView: View {
    @EnvironmentObject private var sync: WatchSyncManager
    @Environment(\.watchVisualTheme) private var theme

    @State private var navPath: [WatchDestination]
    @State private var page: Int

    init(initialScreen: WatchScreen, initialPage: Int = 0) {
        let route: [WatchDestination]
        var startPage = min(max(initialPage, 0), Self.pageCount - 1)
        switch initialScreen {
        case .dashboard: route = []
        case .monitor:
            route = []
            startPage = 2
        case .historySleep: route = [.metricHistory(WatchMetricHistory.sleepID)]
        case .stressDetail: route = [.stressDetail]
        case .checkin: route = [.quickCheckIn]
        case .batteryDetail: route = [.batteryDetail]
        }
        _navPath = State(initialValue: route)
        _page = State(initialValue: startPage)
    }

    var body: some View {
        NavigationStack(path: $navPath) {
            Group {
                if let snapshot = sync.snapshot {
                    TabView(selection: $page) {
                        WatchEnergyHeroPage(snapshot: snapshot)
                            .tag(0)
                            .containerBackground(for: .tabView) { pageBackground(snapshot, accent: batteryAccent(snapshot)) }
                        WatchStressStagePage(snapshot: snapshot)
                            .tag(1)
                            .containerBackground(for: .tabView) {
                                ZStack {
                                    pageBackground(snapshot, accent: WatchTheme.stressAmbientColor(for: snapshot.currentStress))
                                    WatchStressSceneBackdrop(zone: WatchStressStagePage.zone(snapshot))
                                }
                            }
                        ForEach(0..<2, id: \.self) { part in
                            WatchVitalsPage(snapshot: snapshot, part: part)
                                .tag(2 + part)
                                .containerBackground(for: .tabView) { pageBackground(snapshot, accent: WatchTheme.vitalsIndigo) }
                        }
                        WatchTrendActionsPage(snapshot: snapshot)
                            .tag(4)
                            .containerBackground(for: .tabView) { pageBackground(snapshot, accent: batteryAccent(snapshot)) }
                    }
                    .tabViewStyle(.verticalPage)
                    .navigationTitle(Self.title(for: page, snapshot: snapshot, theme: theme))
                } else {
                    ScrollView {
                        WatchWaitingForPhoneView()
                            .padding(.horizontal, 4)
                    }
                    .navigationTitle("VitalPulse")
                    .containerBackground(for: .navigation) {
                        WatchAmbientBackground(accent: WatchTheme.sleep, topOpacity: 0.20)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: WatchDestination.self) { destination in
                switch destination {
                case .batteryDetail: WatchBatteryDetailView()
                case .stressDetail: WatchStressDetailView()
                case .metricHistory(let metricID): WatchMetricHistoryView(metricID: metricID)
                case .radarDetail: WatchRadarDetailView()
                case .quickCheckIn: WatchQuickCheckInPageView()
                }
            }
        }
        .accessibilityIdentifier("watch.screen.dashboard")
    }

    private func batteryAccent(_ s: WatchSyncSnapshot) -> Color {
        s.hasBiometricData ? WatchTheme.batteryColor(for: s.batteryLevel) : WatchTheme.sleep
    }

    private func pageBackground(_ s: WatchSyncSnapshot, accent: Color) -> some View {
        WatchAmbientBackground(accent: accent, topOpacity: 0.20)
    }

    /// Hero · Stress · Saúde 1/2 · Saúde 2/2 · 24h.
    static let pageCount = 5

    /// Micro-rótulo do topo (ao lado da hora do sistema): tema/dia na Página 1, nome curto nas demais.
    /// "Saúde 1/2 · 5/6" cabe sem reticências no 42mm; "… 5/6 Normal" passaria da largura do título.
    static func title(for page: Int, snapshot: WatchSyncSnapshot, theme: WatchVisualTheme) -> String {
        switch page {
        case 1: return "Stress"
        case 2: return "Saúde 1/2 · \(WatchVitalRow.normalCount(in: WatchVitalRow.rows(for: snapshot)))/6"
        case 3: return "Saúde 2/2"
        case 4: return "24h"
        default:
            let day = Self.dayLabel(for: snapshot)
            return theme.shortName.isEmpty ? day : "\(theme.shortName) · \(day)"
        }
    }

    static func dayLabel(for snapshot: WatchSyncSnapshot) -> String {
        guard let date = dayKeyFormatter.date(from: snapshot.dayKey) else { return "Hoje" }
        if Calendar.current.isDateInToday(date) && !snapshot.isMock { return "Hoje" }
        return shortDateFormatter.string(from: date).replacingOccurrences(of: ".", with: "")
    }

    private static let dayKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "d MMM"
        return f
    }()
}

// MARK: - Gauge Semicircular Segmentado de Stress (210° com 20 ticks radiais)

struct WatchSegmentedStressGauge: View {
    let value: Int?
    var size: CGFloat = 76

    private let tickCount = 20
    private let startAngleDeg: Double = 165.0
    private let sweepAngleDeg: Double = 210.0

    var body: some View {
        let band = value.map(WatchTheme.StressBand.init(value:))
        let accent = WatchTheme.stressColor(for: value)
        let activeTicks: Int = {
            guard let value else { return 0 }
            let clamped = min(max(value, 0), 100)
            guard clamped > 0 else { return 1 }
            return max(1, min(tickCount, Int((Double(clamped) / 100.0 * Double(tickCount)).rounded())))
        }()

        return ZStack {
            Canvas { context, canvasSize in
                let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height * 0.56)
                let radius = min(canvasSize.width, canvasSize.height) * 0.46
                let innerR = radius * 0.70
                let outerR = radius * 0.98
                let tickWidth = max(2.0, size * 0.032)

                for idx in 0..<tickCount {
                    let fraction = Double(idx) / Double(tickCount - 1)
                    let deg = startAngleDeg + fraction * sweepAngleDeg
                    let rad = deg * .pi / 180.0
                    let cosA = cos(rad)
                    let sinA = sin(rad)

                    var path = Path()
                    path.move(to: CGPoint(x: center.x + cosA * innerR, y: center.y + sinA * innerR))
                    path.addLine(to: CGPoint(x: center.x + cosA * outerR, y: center.y + sinA * outerR))

                    let isLit = idx < activeTicks
                    let tickColor = isLit ? Self.segmentColor(fraction: fraction) : Color.white.opacity(0.14)

                    context.stroke(
                        path,
                        with: .color(tickColor),
                        style: StrokeStyle(lineWidth: tickWidth, lineCap: .round)
                    )
                }
            }

            VStack(spacing: -1) {
                Text(value.map(String.init) ?? "--")
                    .font(.system(size: size * 0.28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(WatchTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text(band?.label ?? "Sem dado")
                    .font(.system(size: max(9, size * 0.125), weight: .semibold))
                    .foregroundStyle(accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .offset(y: size * 0.09)
        }
        .frame(width: size, height: size * 0.86)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Stress atual")
        .accessibilityValue(value.map { "\($0), \(band?.label ?? "")" } ?? "Sem leitura")
    }

    private static func segmentColor(fraction: Double) -> Color {
        switch fraction {
        case ..<0.30: return Color(hex: WatchTheme.Hex.stressRest)
        case 0.30..<0.55: return Color(hex: WatchTheme.Hex.stressLow)
        case 0.55..<0.78: return Color(hex: WatchTheme.Hex.stressMedium)
        default: return Color(hex: WatchTheme.Hex.stressHigh)
        }
    }
}

// MARK: - Componentes comuns compartilhados

struct WatchOfflineMicroBadge: View {
    @EnvironmentObject private var sync: WatchSyncManager

    var body: some View {
        if showsOfflineBadge {
            HStack(spacing: 3) {
                Image(systemName: "iphone.slash")
                    .font(.system(size: 9, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                Text("Offline")
                    .font(.system(size: 10, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(WatchTheme.drain)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule(style: .continuous).fill(WatchTheme.drain.opacity(0.16)))
            .overlay(Capsule(style: .continuous).strokeBorder(WatchTheme.drain.opacity(0.35), lineWidth: 0.6))
            .accessibilityLabel("iPhone fora de alcance, exibindo último dado sincronizado")
            .accessibilityIdentifier("watch.banner.offline")
        }
    }

    private var showsOfflineBadge: Bool {
        sync.snapshot != nil && sync.lastSyncedAt != nil && sync.isPhoneOffline
    }
}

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
                                    Image(systemName: "arrow.clockwise")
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
                        Image(systemName: "arrow.clockwise")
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

enum WatchLaunchOptions {
    static let scrollAnchor: String? = {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-useMockData"),
              let index = args.firstIndex(of: "-watchScrollTo"),
              args.index(after: index) < args.endIndex else { return nil }
        return args[args.index(after: index)].lowercased()
    }()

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
