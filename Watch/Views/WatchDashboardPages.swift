import SwiftUI

// MARK: - Tokens do tema ativo usados pelas páginas

extension WatchVisualTheme {
    var primaryText: Color {
        switch self {
        case .artDeco: return WatchTheme.artDecoIvory
        case .solarpunk: return WatchTheme.solarpunkCream
        case .californiaSurf: return WatchTheme.californiaSurfCream
        case .classic, .eightBit, .pitWall: return WatchTheme.textPrimary
        }
    }

    var effortColor: Color {
        switch self {
        case .classic: return Color(hex: WatchTheme.Hex.stressMedium)
        case .eightBit: return Color(hex: WatchTheme.Hex.eightBitCoralAlert)
        case .pitWall: return WatchTheme.pitWallRed
        case .solarpunk: return WatchTheme.solarpunkTerracotta
        case .artDeco: return WatchTheme.artDecoCrimson
        case .californiaSurf: return WatchTheme.californiaSurfOrange
        }
    }

    var sleepColor: Color {
        switch self {
        case .classic: return WatchTheme.sleep
        case .eightBit: return Color(hex: WatchTheme.Hex.eightBitCyanSleep)
        case .pitWall: return WatchTheme.pitWallCyan
        case .solarpunk: return WatchTheme.solarpunkDew
        case .artDeco: return WatchTheme.artDecoGoldHighlight
        case .californiaSurf: return WatchTheme.californiaSurfTurquoise
        }
    }

    /// Cor do marcador brilhante das mini-barras e da ponta da sparkline.
    var markerColor: Color {
        switch self {
        case .classic: return WatchTheme.textPrimary
        case .eightBit: return Color(hex: WatchTheme.Hex.eightBitGoldXP)
        case .pitWall: return WatchTheme.pitWallCyan
        case .solarpunk: return WatchTheme.solarpunkDew
        case .artDeco: return WatchTheme.artDecoGoldHighlight
        case .californiaSurf: return WatchTheme.californiaSurfMustard
        }
    }

    /// Botão "+" (Check-in) no topo das páginas.
    var checkInButtonColor: Color {
        switch self {
        case .classic: return WatchTheme.checkIn
        case .eightBit: return Color(hex: WatchTheme.Hex.eightBitGoldXP)
        case .pitWall: return WatchTheme.pitWallRed
        case .solarpunk: return WatchTheme.solarpunkBrass
        case .artDeco: return WatchTheme.artDecoEmerald
        case .californiaSurf: return WatchTheme.californiaSurfOrange
        }
    }

    var inRangeColor: Color { WatchTheme.batteryColor(for: 100, visualTheme: self) }
    var warningColor: Color { WatchTheme.batteryColor(for: 50, visualTheme: self) }
    var lowColor: Color { WatchTheme.batteryColor(for: 10, visualTheme: self) }

    func numberFont(_ size: CGFloat) -> Font {
        switch self {
        case .eightBit: return WatchTheme.pixelNumberFont(size: size * 0.74, relativeTo: .title3)
        case .pitWall: return WatchTheme.pitWallMonoFont(size: size * 0.92, weight: .bold)
        case .artDeco: return .system(size: size, weight: .semibold, design: .serif)
        case .classic, .solarpunk, .californiaSurf: return .system(size: size, weight: .bold, design: .rounded)
        }
    }

    func labelFont(_ size: CGFloat) -> Font {
        switch self {
        case .pitWall: return WatchTheme.pitWallMonoFont(size: size * 0.95, weight: .semibold)
        case .artDeco: return .system(size: size, weight: .medium, design: .serif)
        case .classic, .eightBit, .solarpunk, .californiaSurf: return .system(size: size, weight: .medium, design: .rounded)
        }
    }

    /// Telemetria do F1 em caixa alta; demais temas mantêm o texto natural.
    func label(_ text: String) -> String {
        self == .pitWall ? text.uppercased() : text
    }
}

extension StressMoodLevel {
    /// Rótulo curto de zona no pulso (mesmos cortes 25/50/75 do iPhone).
    var watchLabel: String {
        switch self {
        case .great: return "Baixo"
        case .normal: return "Normal"
        case .payAttention: return "Atenção"
        case .overload: return "Alto"
        }
    }
}

private extension View {
    /// Usa a faixa vazia de baixo; 16 pt mantém barra e card fora da curva da tela.
    func watchPageBottom() -> some View {
        padding(.bottom, 16)
            .ignoresSafeArea(.container, edges: .bottom)
    }
}

// MARK: - Cenário + personagem (fundo das páginas Energia e Stress)

/// Cenário do tema em tela cheia, dissolvendo na cor do estado, com o personagem grande por cima.
/// O personagem "respira" só na página visível; para com o pulso abaixado ou com Reduzir Movimento.
struct WatchCompanionBackdrop: View {
    enum Framing { case bust, full }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    let scene: String
    let character: String
    let pixel: Bool
    let accent: Color
    let framing: Framing
    let isActive: Bool

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack(alignment: .top) {
                Color.black
                LinearGradient(colors: [accent.opacity(0.55), accent.opacity(0.30)], startPoint: .top, endPoint: .bottom)

                Image(scene)
                    .resizable()
                    .interpolation(pixel ? .none : .high)
                    .scaledToFill()
                    .frame(width: w, height: h * 0.82)
                    .clipped()
                    .overlay {
                        LinearGradient(
                            stops: [
                                .init(color: .black.opacity(0.55), location: 0),
                                .init(color: .black.opacity(0.08), location: 0.30),
                                .init(color: .clear, location: 1)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                    .mask {
                        LinearGradient(
                            stops: [.init(color: .black, location: 0.60), .init(color: .clear, location: 1)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }

                RadialGradient(colors: [accent.opacity(0.55), .clear], center: .center, startRadius: 10, endRadius: w * 0.48)
                    .frame(width: w, height: w * 0.96)
                    .offset(y: h * 0.06)

                characterView(width: w, height: h)

                // Véu na base: número e barra sempre legíveis sobre qualquer cenário.
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.50),
                        .init(color: .black.opacity(0.66), location: 0.70),
                        .init(color: .black.opacity(0.50), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(width: w, height: h)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func characterView(width: CGFloat, height: CGFloat) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: !isActive || reduceMotion || isLuminanceReduced)) { context in
            let phase = sin(context.date.timeIntervalSinceReferenceDate * 1.9)
            sprite(width: width, height: height)
                .scaleEffect(x: 1, y: 1 + 0.012 * phase, anchor: .bottom)
                .offset(y: -1.6 * phase)
        }
    }

    @ViewBuilder
    private func sprite(width: CGFloat, height: CGFloat) -> some View {
        switch framing {
        case .bust:
            WatchThemedSprite(name: character, pixel: pixel)
                .frame(height: height * 0.86)
                .mask {
                    LinearGradient(
                        stops: [.init(color: .black, location: 0.54), .init(color: .clear, location: 0.70)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .frame(width: width)
                .padding(.top, height * 0.13)
        case .full:
            WatchThemedSprite(name: character, pixel: pixel)
                .frame(width: width * 0.86, height: height * 0.50, alignment: .bottom)
                .background(alignment: .bottom) {
                    Ellipse()
                        .fill(Color.black.opacity(0.5))
                        .frame(width: width * 0.42, height: 12)
                        .blur(radius: 4)
                        .offset(y: 5)
                }
                .padding(.top, height * 0.13)
        }
    }
}

// MARK: - Página 1 — Energia

struct WatchEnergyHeroPage: View {
    @Environment(\.watchVisualTheme) private var theme
    let snapshot: WatchSyncSnapshot

    var body: some View {
        let s = snapshot
        let accent = s.hasBiometricData ? WatchTheme.batteryColor(for: s.batteryLevel, visualTheme: theme) : WatchTheme.textSecondary
        let status = s.hasBiometricData ? WatchTheme.batteryStatusLabel(for: s.batteryLevel) : "Sem dados"
        let caption = (s.isCalibrating ? s.calibrationProgressText : nil) ?? WatchRootDashboardView.dayLabel(for: s)
        let hasSleep = s.sleepScore != nil || (s.formattedSleepDuration != "0h 00m" && !s.formattedSleepDuration.isEmpty)

        VStack(spacing: 0) {
            HStack {
                WatchCornerGauge(
                    key: .effort,
                    title: "Esforço",
                    value: s.dailyStrainPercent.map(String.init) ?? "--",
                    spokenValue: s.dailyStrainPercent.map { "\($0)%" } ?? "Sem dados",
                    progress: Double(s.dailyStrainPercent ?? 0) / 100.0,
                    tint: theme.effortColor
                )
                .accessibilityIdentifier("watch.pill.effort")

                Spacer()

                NavigationLink(value: WatchDestination.metricHistory(WatchMetricHistory.sleepID)) {
                    WatchCornerGauge(
                        key: .sleep,
                        title: "Sono",
                        value: hasSleep ? Self.compactDuration(s.formattedSleepDuration) : "--",
                        spokenValue: hasSleep ? s.formattedSleepDuration : "Sem dados",
                        progress: Double(s.sleepScore ?? 0) / 100.0,
                        tint: theme.sleepColor
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch.pill.sleep")
            }
            .padding(.top, 14)

            Spacer(minLength: 0)

            NavigationLink(value: WatchDestination.batteryDetail) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .center, spacing: 8) {
                        Text(s.hasBiometricData ? "\(s.batteryLevel)" : "--")
                            .font(theme.numberFont(48))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(theme.primaryText)
                            .lineLimit(1)
                            .fixedSize()
                        VStack(alignment: .leading, spacing: 0) {
                            Text(theme.label(status))
                                .font(theme.labelFont(18).weight(.bold))
                                .foregroundStyle(accent)
                                .shadow(color: .black.opacity(0.8), radius: 3)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            HStack(spacing: 4) {
                                Text(caption)
                                    .font(theme.labelFont(12))
                                    .foregroundStyle(theme.primaryText.opacity(0.85))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                WatchOfflineMicroBadge(iconOnly: true)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    WatchBatteryBar(level: s.hasBiometricData ? s.batteryLevel : 0, tint: accent)
                        .frame(height: 12)
                }
                .contentShape(Rectangle())
                .animation(.spring(response: 0.6, dampingFraction: 0.85), value: s.batteryLevel)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Bateria Corporal")
            .accessibilityValue(s.hasBiometricData ? "\(s.batteryLevel) de 100, \(status), \(caption)" : "Sem dados")
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("watch.hero.battery")
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .watchPageBottom()
        .accessibilityIdentifier("watch.page.hero")
    }

    /// "7h 32m" → "7h32", para caber dentro do mini-anel.
    static func compactDuration(_ text: String) -> String {
        text.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "m", with: "")
    }
}

/// Mini-medidor redondo dos cantos: anel do tema com ícone e valor.
struct WatchCornerGauge: View {
    @Environment(\.watchVisualTheme) private var theme
    let key: BiomarkerKey
    let title: String
    let value: String
    let spokenValue: String
    let progress: Double
    let tint: Color

    var body: some View {
        ZStack {
            Circle().fill(Color.black.opacity(0.62))
            WatchMiniRing(progress: progress, tint: tint, thickness: 4)
            VStack(spacing: -1) {
                WatchBiomarkerIcon(key: key, size: 13, tint: tint)
                Text(value)
                    .font(theme.numberFont(12.5))
                    .monospacedDigit()
                    .foregroundStyle(theme.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: 31)
            }
        }
        .frame(width: 44, height: 44)
        .contentShape(Circle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(spokenValue)
    }
}

/// Barra grossa da bateria: cápsula, blocos HP (8-Bit) ou faixa reta (F1).
struct WatchBatteryBar: View {
    @Environment(\.watchVisualTheme) private var theme
    let level: Int
    let tint: Color

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme == .eightBit || theme == .pitWall ? 1 : 6, style: .continuous)
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                shape.fill(Color.white.opacity(0.22))
                shape
                    .fill(LinearGradient(colors: [tint.opacity(0.72), tint], startPoint: .leading, endPoint: .trailing))
                    .frame(width: level > 0 ? max(12, geo.size.width * CGFloat(min(level, 100)) / 100) : 0)
            }
            .mask {
                HStack(spacing: theme == .eightBit ? 2 : 0) {
                    ForEach(0..<(theme == .eightBit ? 12 : 1), id: \.self) { _ in Rectangle() }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Mini-anel no estilo do tema (blocos HP, tacômetro, ramos, sunburst ou anel limpo).
struct WatchMiniRing: View {
    @Environment(\.watchVisualTheme) private var theme
    let progress: Double
    let tint: Color
    var thickness: CGFloat = 3

    var body: some View {
        let clamped = min(max(progress, 0), 1)
        switch theme {
        case .eightBit:
            WatchPixelHPRingView(progress: clamped, activeColor: tint, thickness: thickness + 0.6, segmentCount: 10)
        case .pitWall:
            WatchPitWallMiniTachRingView(progress: clamped, activeColor: tint, thickness: thickness)
        case .solarpunk:
            WatchSolarpunkMiniRingView(progress: clamped, activeColor: tint, thickness: thickness)
        case .artDeco:
            WatchArtDecoMiniRingView(progress: clamped, activeColor: tint, thickness: thickness)
        case .classic, .californiaSurf:
            ZStack {
                Circle().stroke(WatchTheme.trackFill, lineWidth: thickness)
                Circle()
                    .trim(from: 0, to: max(0.02, clamped))
                    .stroke(tint, style: StrokeStyle(lineWidth: thickness, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .padding(thickness / 2)
        }
    }
}

// MARK: - Página 2 — Palco do Mascote de Stress

struct WatchStressStagePage: View {
    @Environment(\.watchVisualTheme) private var theme
    let snapshot: WatchSyncSnapshot

    /// Leitura atual (nil sem dado ou em `-watchMockEmptyStress`) e zona do mascote/cenário.
    static func reading(_ s: WatchSyncSnapshot) -> Int? {
        WatchLaunchOptions.mockEmptyStress ? nil : s.currentStress
    }

    static func zone(_ s: WatchSyncSnapshot) -> StressZone {
        StressAnalyticsEngine.moodLevel(for: reading(s)) ?? .normal
    }

    var body: some View {
        let s = snapshot
        let current = Self.reading(s)
        let zone = Self.zone(s)
        let status = current == nil ? "Sem dado" : zone.watchLabel

        VStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 8) {
                    Text(current.map(String.init) ?? "--")
                        .font(theme.numberFont(44))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(theme.primaryText)
                        .lineLimit(1)
                        .fixedSize()
                    VStack(alignment: .leading, spacing: 0) {
                        Text(theme.label(status))
                            .font(theme.labelFont(18).weight(.bold))
                            .foregroundStyle(WatchTheme.stressColor(for: current))
                            .shadow(color: .black.opacity(0.8), radius: 3)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        if current != nil {
                            Text("Méd \(WatchFormat.integer(s.averageStress)) · Pico \(WatchFormat.integer(s.highestStress))")
                                .font(theme.labelFont(12))
                                .foregroundStyle(theme.primaryText.opacity(0.85))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                    }
                    Spacer(minLength: 0)
                }
                WatchStressZoneBar(value: current)
                    .frame(height: 18)
            }
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Stress")
        .accessibilityValue(current.map { "\($0) de 100, \(status)" } ?? "Sem leitura")
        .modifier(WatchPageLink(destination: .stressDetail))
        .watchPageBottom()
        .accessibilityIdentifier("watch.page.stress")
    }
}

/// Página inteira tocável (o personagem fica no fundo, mas o toque nele também abre o detalhe).
private struct WatchPageLink: ViewModifier {
    let destination: WatchDestination

    func body(content: Content) -> some View {
        NavigationLink(value: destination) { content }
            .buttonStyle(.plain)
    }
}

/// Barra grossa de zona autonômica (4 zonas 0–25–50–75–100) com marcador no valor atual.
struct WatchStressZoneBar: View {
    @Environment(\.watchVisualTheme) private var theme
    let value: Int?

    var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            let trackH: CGFloat = 10
            let y = (size.height - trackH) / 2
            let gap: CGFloat = 3
            let segW = (size.width - gap * 3) / 4
            for (idx, band) in WatchTheme.StressBand.allCases.enumerated() {
                let rect = CGRect(x: CGFloat(idx) * (segW + gap), y: y, width: segW, height: trackH)
                let path = theme == .eightBit || theme == .pitWall
                    ? Path(rect)
                    : Path(roundedRect: rect, cornerRadius: trackH / 2)
                context.fill(path, with: .color(band.color.opacity(value == nil ? 0.4 : 0.95)))
            }
            guard let value else { return }
            let x = min(max(size.width * CGFloat(value) / 100, 8), size.width - 8)
            WatchMarker.draw(context, at: CGPoint(x: x, y: size.height / 2), theme: theme, color: theme.markerColor, glow: WatchTheme.stressColor(for: value), size: 15)
        }
    }
}

// MARK: - Página 3 — Sinais

/// Linha do Monitor de Saúde: valor de hoje + posição na faixa pessoal (zona ideal no centro).
struct WatchVitalRow: Identifiable, Equatable {
    let key: BiomarkerKey
    let title: String
    let value: String
    let unit: String?
    let historyID: String?
    /// 0...1 na mini-barra (zona ideal ocupa 0.3...0.7); `nil` sem leitura.
    let position: Double?
    let inRange: Bool?

    var id: String { key.rawValue }

    static let zoneStart = PersonalRangeBar.zone.lowerBound
    static let zoneEnd = PersonalRangeBar.zone.upperBound

    static func placement(value: Double?, low: Double, high: Double) -> (position: Double?, inRange: Bool?) {
        guard let value, let position = PersonalRangeBar.position(of: value, low: low, high: high) else {
            return (nil, nil)
        }
        return (position, value >= low && value <= high)
    }

    static func normalCount(in rows: [WatchVitalRow]) -> Int {
        rows.filter { $0.inRange == true }.count
    }

    /// Frase do topo da página Sinais (só conta quem tem leitura).
    static func headline(for rows: [WatchVitalRow]) -> String {
        let out = rows.filter { $0.inRange == false }
        if rows.allSatisfy({ $0.inRange == nil }) { return "Sem leituras" }
        switch out.count {
        case 0: return "Tudo na faixa"
        case 1: return "\(out[0].title) fora da faixa"
        default: return "\(out.count) sinais fora da faixa"
        }
    }

    var statusText: String {
        guard let inRange, let position else { return "Sem leitura" }
        if inRange { return "Na faixa" }
        return position > 0.5 ? "Acima" : "Abaixo"
    }

    static func rows(for s: WatchSyncSnapshot) -> [WatchVitalRow] {
        func make(
            _ key: BiomarkerKey, _ title: String, historyID: String?,
            value: Double?, display: String?, unit: String?, fallback: ClosedRange<Double>
        ) -> WatchVitalRow {
            let history = historyID.flatMap { s.history(for: $0) }
            // Hoje = último ponto da série (mesma unidade da faixa pessoal); senão, o valor do snapshot.
            let today = history?.recentPoints.last.flatMap { $0 } ?? value
            let low = history?.baselineMin ?? fallback.lowerBound
            let high = history?.baselineMax ?? fallback.upperBound
            let place = placement(value: today, low: low, high: high)
            let hasValue = display != nil
            return WatchVitalRow(
                key: key, title: title,
                value: display ?? "--", unit: hasValue ? unit : nil,
                historyID: historyID,
                position: hasValue ? place.position : nil,
                inRange: hasValue ? place.inRange : nil
            )
        }

        // Mesma FC do card "FC Repouso" do iPhone (repouso da Apple; sem ela, FC média no sono).
        let hr = s.restingHRBpm ?? s.nocturnalLowestHRBpm
        let tempDisplay: String? = s.wristTempCelsius.map { DecimalFormat.string($0, digits: 1) }
            ?? s.wristTempDeltaCelsius.map { DecimalFormat.signed($0, digits: 1) }
        let hasSleep = s.sleepScore != nil || (s.formattedSleepDuration != "0h 00m" && !s.formattedSleepDuration.isEmpty)

        return [
            make(.respiration, "Respiração", historyID: WatchMetricHistory.respiratoryRateID,
                 value: s.respiratoryRateBrpm, display: s.respiratoryRateBrpm.map { DecimalFormat.string($0, digits: 1) },
                 unit: "rpm", fallback: 12...20),
            make(.nocturnalHR, "FC Repouso", historyID: WatchMetricHistory.restingHRID,
                 value: hr, display: hr.map { DecimalFormat.string($0, digits: 1) }, unit: "bpm", fallback: 40...60),
            make(.hrv, s.hrvLabel, historyID: WatchMetricHistory.hrvID,
                 value: s.hrvValueMs, display: s.hrvValueMs.map { DecimalFormat.string($0, digits: 1) }, unit: "ms", fallback: 30...80),
            make(.wristTemp, "Temp. Pulso", historyID: WatchMetricHistory.wristTempID,
                 value: s.wristTempCelsius ?? s.wristTempDeltaCelsius, display: tempDisplay, unit: "°C",
                 fallback: s.wristTempCelsius != nil ? 35.5...36.5 : -0.5...0.5),
            make(.sleep, "Sono", historyID: WatchMetricHistory.sleepID,
                 value: nil, display: hasSleep ? s.formattedSleepDuration : nil, unit: nil, fallback: 7...9),
            make(.spo2, "SpO2", historyID: nil,
                 value: s.oxygenSaturationPercent, display: s.oxygenSaturationPercent.map { String(format: "%.0f%%", $0) },
                 unit: nil, fallback: 95...100)
        ]
    }
}

extension BiomarkerKey {
    var tint: Color {
        switch self {
        case .respiration: return WatchTheme.workout
        case .nocturnalHR: return WatchTheme.heart
        case .hrv: return WatchTheme.hrv
        case .wristTemp: return WatchTheme.drain
        case .sleep: return WatchTheme.sleep
        case .spo2: return Color(hex: WatchTheme.Hex.spo2)
        case .battery: return WatchTheme.charge
        case .effort: return Color(hex: WatchTheme.Hex.stressMedium)
        }
    }
}

/// Os 6 sinais num só gráfico: cada coluna é um sinal, a faixa comum é o normal da pessoa.
/// Tocar numa coluna mostra o valor no card; tocar no card abre o histórico de 14 dias.
struct WatchVitalsPage: View {
    @Environment(\.watchVisualTheme) private var theme
    @State private var selected: BiomarkerKey?
    let snapshot: WatchSyncSnapshot

    var body: some View {
        let rows = WatchVitalRow.rows(for: snapshot)
        let current = rows.first { $0.key == selected } ?? rows.first { $0.inRange == false } ?? rows[0]

        VStack(spacing: 4) {
            header(rows)
            chart(rows, current: current)
            cardLink(current)
        }
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .watchPageBottom()
        .sensoryFeedback(.selection, trigger: selected)
        .accessibilityIdentifier("watch.page.vitals")
    }

    private func header(_ rows: [WatchVitalRow]) -> some View {
        let resolver = WatchThemeAssetResolver(visualTheme: theme)
        let zone: StressZone = rows.contains { $0.inRange == false } ? .payAttention
            : (WatchVitalRow.normalCount(in: rows) > 0 ? .great : .normal)
        return HStack(spacing: 6) {
            WatchThemedSprite(name: resolver.stressCharacterAsset(for: zone), pixel: resolver.usesPixelInterpolation)
                .frame(width: 34, height: 34)
                .accessibilityHidden(true)
            Text(WatchVitalRow.headline(for: rows))
                .font(theme.labelFont(15).weight(.bold))
                .foregroundStyle(theme.primaryText)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func chart(_ rows: [WatchVitalRow], current: WatchVitalRow) -> some View {
        HStack(spacing: 2) {
            ForEach(rows) { row in
                Button {
                    selected = row.key
                } label: {
                    column(row, isSelected: row.key == current.key)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(row.title)
                .accessibilityValue("\(row.value) \(row.unit ?? ""), \(row.statusText)")
                .accessibilityAddTraits(row.key == current.key ? .isSelected : [])
                .accessibilityIdentifier("watch.vitals.\(row.id)")
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func column(_ row: WatchVitalRow, isSelected: Bool) -> some View {
        let markerColor = row.inRange == false ? theme.warningColor : row.key.tint
        let square = theme == .eightBit || theme == .pitWall
        return VStack(spacing: 3) {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                ZStack(alignment: .top) {
                    // Faixa pessoal: emenda com a das colunas vizinhas.
                    Rectangle()
                        .fill(theme.inRangeColor.opacity(0.26))
                        .frame(width: w + 2, height: h * (WatchVitalRow.zoneEnd - WatchVitalRow.zoneStart))
                        .offset(y: h * (1 - WatchVitalRow.zoneEnd))
                    RoundedRectangle(cornerRadius: square ? 0 : 4)
                        .fill(row.key.tint.opacity(isSelected ? 0.62 : 0.34))
                        .frame(width: 8, height: h)
                    if let position = row.position {
                        RoundedRectangle(cornerRadius: square ? 2 : 8)
                            .fill(markerColor)
                            .overlay(RoundedRectangle(cornerRadius: square ? 2 : 8).strokeBorder(Color.white, lineWidth: 2))
                            .frame(width: 16, height: 16)
                            .shadow(color: markerColor, radius: 5)
                            .offset(y: min(max(h * (1 - position) - 8, 0), h - 16))
                    }
                }
                .frame(width: w, height: h)
            }
            WatchBiomarkerIcon(key: row.key, size: 17, tint: row.key.tint)
        }
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: square ? 2 : 9).fill(Color.white.opacity(isSelected ? 0.16 : 0))
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func cardLink(_ row: WatchVitalRow) -> some View {
        if let historyID = row.historyID {
            NavigationLink(value: WatchDestination.metricHistory(historyID)) {
                card(row)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Abre o histórico de 14 dias")
        } else {
            card(row)
        }
    }

    private func card(_ row: WatchVitalRow) -> some View {
        let tint = row.inRange == false ? theme.warningColor : row.key.tint
        return HStack(spacing: 4) {
            VStack(alignment: .leading, spacing: 0) {
                Text(theme.label(row.title))
                    .font(theme.labelFont(12))
                    .foregroundStyle(theme.primaryText.opacity(0.8))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(row.value)
                        .font(theme.numberFont(19))
                        .monospacedDigit()
                        .foregroundStyle(theme.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if let unit = row.unit {
                        Text(unit)
                            .font(theme.labelFont(12))
                            .foregroundStyle(theme.primaryText.opacity(0.8))
                            .fixedSize()
                    }
                }
            }
            Spacer(minLength: 2)
            Text(theme.label(row.statusText))
                .font(theme.labelFont(13).weight(.bold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            if row.historyID != nil {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(theme.primaryText.opacity(0.6))
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 40)
        .watchGlassCard(tint: tint, cornerRadius: 14, isSelected: true)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Marcador brilhante no estilo de cada tema (bloco, cursor, menisco, losango, sol ou ponto).
enum WatchMarker {
    static func draw(_ context: GraphicsContext, at p: CGPoint, theme: WatchVisualTheme, color: Color, glow: Color, size: CGFloat) {
        let r = size / 2
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: 2.4))
            layer.fill(Path(ellipseIn: CGRect(x: p.x - r - 1.5, y: p.y - r - 1.5, width: size + 3, height: size + 3)), with: .color(glow.opacity(0.85)))
        }
        switch theme {
        case .eightBit:
            let rect = CGRect(x: p.x - r, y: p.y - r, width: size, height: size)
            context.fill(Path(rect), with: .color(color))
            context.stroke(Path(rect), with: .color(WatchTheme.eightBitOutline), lineWidth: 1)
        case .pitWall:
            var cursor = Path()
            cursor.addRect(CGRect(x: p.x - 0.9, y: p.y - r - 1, width: 1.8, height: size + 2))
            context.fill(cursor, with: .color(color))
        case .artDeco:
            var diamond = Path()
            diamond.move(to: CGPoint(x: p.x, y: p.y - r - 0.8))
            diamond.addLine(to: CGPoint(x: p.x + r, y: p.y))
            diamond.addLine(to: CGPoint(x: p.x, y: p.y + r + 0.8))
            diamond.addLine(to: CGPoint(x: p.x - r, y: p.y))
            diamond.closeSubpath()
            context.fill(diamond, with: .color(color))
            context.stroke(diamond, with: .color(WatchTheme.artDecoBackground), lineWidth: 0.7)
        case .californiaSurf:
            for idx in 0..<8 {
                let a = Double(idx) / 8.0 * 2.0 * .pi
                var ray = Path()
                ray.move(to: CGPoint(x: p.x + cos(a) * r * 1.05, y: p.y + sin(a) * r * 1.05))
                ray.addLine(to: CGPoint(x: p.x + cos(a) * r * 1.5, y: p.y + sin(a) * r * 1.5))
                context.stroke(ray, with: .color(color), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
            }
            let disc = Path(ellipseIn: CGRect(x: p.x - r * 0.8, y: p.y - r * 0.8, width: r * 1.6, height: r * 1.6))
            context.fill(disc, with: .color(color))
        case .solarpunk:
            // Menisco: gota de orvalho com reflexo creme.
            let drop = Path(ellipseIn: CGRect(x: p.x - r * 0.75, y: p.y - r * 1.05, width: r * 1.5, height: r * 2.1))
            context.fill(drop, with: .color(color))
            context.fill(Path(ellipseIn: CGRect(x: p.x - r * 0.35, y: p.y - r * 0.7, width: r * 0.5, height: r * 0.6)), with: .color(WatchTheme.solarpunkCream.opacity(0.85)))
        case .classic:
            let dot = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: size, height: size))
            context.fill(dot, with: .color(color))
            context.stroke(dot, with: .color(glow), lineWidth: 1.2)
        }
    }
}

// MARK: - Curva da Bateria no dia

/// Sparkline da Bateria Corporal (48 blocos de 30 min) no traço do tema:
/// degrau (8-Bit), segmentos técnicos com grade (F1) ou curva suave (demais).
struct WatchBatterySparkline: View {
    @Environment(\.watchVisualTheme) private var theme
    let points: [CompactBatteryPoint]
    let tint: Color

    var body: some View {
        VStack(spacing: 1) {
            Canvas(rendersAsynchronously: false) { context, size in
                let sorted = points.sorted { $0.index < $1.index }
                guard sorted.count > 1 else { return }
                let pad: CGFloat = 4
                let maxIndex = CGFloat(max(WatchSyncSnapshot.maxBatteryPoints - 1, sorted[sorted.count - 1].index))
                let pts: [CGPoint] = sorted.map { p in
                    CGPoint(
                        x: pad + (size.width - pad * 2) * CGFloat(p.index) / maxIndex,
                        y: pad + (size.height - pad * 2) * (1 - CGFloat(min(max(p.level, 0), 100)) / 100)
                    )
                }

                for level in [0.25, 0.5, 0.75] {
                    var grid = Path()
                    let y = pad + (size.height - pad * 2) * CGFloat(level)
                    grid.move(to: CGPoint(x: pad, y: y))
                    grid.addLine(to: CGPoint(x: size.width - pad, y: y))
                    let dash: [CGFloat] = theme == .pitWall ? [2, 2] : []
                    context.stroke(grid, with: .color(gridColor), style: StrokeStyle(lineWidth: 0.5, dash: dash))
                }

                var line = Path()
                line.move(to: pts[0])
                for idx in 1..<pts.count {
                    let a = pts[idx - 1]
                    let b = pts[idx]
                    switch theme {
                    case .eightBit:
                        line.addLine(to: CGPoint(x: b.x, y: a.y))
                        line.addLine(to: b)
                    case .pitWall:
                        line.addLine(to: b)
                    case .classic, .solarpunk, .artDeco, .californiaSurf:
                        let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
                        line.addQuadCurve(to: mid, control: a)
                        if idx == pts.count - 1 { line.addQuadCurve(to: b, control: mid) }
                    }
                }

                var area = line
                area.addLine(to: CGPoint(x: pts[pts.count - 1].x, y: size.height))
                area.addLine(to: CGPoint(x: pts[0].x, y: size.height))
                area.closeSubpath()
                context.fill(
                    area,
                    with: .linearGradient(
                        Gradient(colors: [tint.opacity(0.60), tint.opacity(0.06)]),
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: 0, y: size.height)
                    )
                )
                let eightBit = theme == .eightBit
                context.stroke(
                    line,
                    with: .color(tint),
                    style: StrokeStyle(
                        lineWidth: eightBit ? 3 : 2.6,
                        lineCap: eightBit ? .square : .round,
                        lineJoin: eightBit ? .miter : .round
                    )
                )
                WatchMarker.draw(context, at: pts[pts.count - 1], theme: theme, color: theme.markerColor, glow: tint, size: 7)
            }

            HStack {
                Text("00h")
                Spacer()
                Text("12h")
                Spacer()
                Text("24h")
            }
            .font(.system(size: 11, weight: .medium, design: theme == .pitWall ? .monospaced : .rounded))
            .foregroundStyle(WatchTheme.textTertiary)
            .padding(.horizontal, 2)
        }
        .accessibilityHidden(true)
    }

    private var gridColor: Color {
        switch theme {
        case .pitWall: return WatchTheme.pitWallCyan.opacity(0.22)
        case .artDeco: return WatchTheme.artDecoGold.opacity(0.22)
        case .eightBit: return WatchTheme.eightBitBorder.opacity(0.7)
        case .solarpunk: return WatchTheme.solarpunkBrass.opacity(0.20)
        case .californiaSurf: return WatchTheme.californiaSurfOrange.opacity(0.20)
        case .classic: return WatchTheme.hairline
        }
    }
}
