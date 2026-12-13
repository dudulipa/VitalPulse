import SwiftUI

/// Rotas tipadas do único `NavigationStack` do Apple Watch (UI v2).
enum WatchDestination: Hashable {
    case batteryDetail
    case stressDetail
    case metricHistory(String)
    case radarDetail
    case quickCheckIn
}

/// Tela Única Contínua do VitalPulseWatch (UI v2 — inspirada no Bevel, otimizada para 42mm).
///
/// Tela única contínua: um único `NavigationStack` com `ScrollView` fluido sobre
/// fundo OLED preto puro, dividido em:
/// 1. Toolbar superior nativa (Sincronizar + Check-in Rápido) e cabeçalho de data;
/// 2. Seção 1 — Trio de Anéis Hero (Stress · Bateria Corporal · Sono);
/// 3. Seção 2 — Cartão unificado "Stress & Energia" (Gauge semicircular segmentado + Barra de energia 16 segmentos);
/// 4. Seção 3 — "Monitor de Saúde" (grade 2 colunas interativa com drill-down para histórico 14d).
struct WatchRootDashboardView: View {
    @EnvironmentObject private var sync: WatchSyncManager
    @Environment(\.watchEightBitTheme) private var isEightBit
    @Environment(\.watchVisualTheme) private var visualTheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isPitWall: Bool { visualTheme == .pitWall }
    private var isSolarpunk: Bool { visualTheme == .solarpunk }
    private var isArtDeco: Bool { visualTheme == .artDeco }
    private var isCaliforniaSurf: Bool { visualTheme == .californiaSurf }

    @State private var navPath: [WatchDestination]
    @State private var didApplyInitialScroll = false
    private let initialScreen: WatchScreen

    init(initialScreen: WatchScreen) {
        self.initialScreen = initialScreen
        let initialRoute: [WatchDestination]
        switch initialScreen {
        case .dashboard, .monitor:
            initialRoute = []
        case .historySleep:
            initialRoute = [.metricHistory(WatchMetricHistory.sleepID)]
        case .stressDetail:
            initialRoute = [.stressDetail]
        case .checkin:
            initialRoute = [.quickCheckIn]
        case .batteryDetail:
            initialRoute = [.batteryDetail]
        }
        _navPath = State(initialValue: initialRoute)
    }

    var body: some View {
        NavigationStack(path: $navPath) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        headerRow

                        if let snapshot = sync.snapshot {
                            heroRingsSection(snapshot)
                                .id("dashboard")

                            stressEnergyCard(snapshot)
                                .id("stressEnergy")

                            healthMonitorSection(snapshot)
                                .id("monitor")

                            footerSection
                        } else {
                            WatchWaitingForPhoneView()
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.bottom, 18)
                }
                .onAppear {
                    guard !didApplyInitialScroll else { return }
                    didApplyInitialScroll = true
                    if initialScreen == .monitor {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            proxy.scrollTo("monitor", anchor: .top)
                        }
                    } else if let anchor = WatchLaunchOptions.scrollAnchor {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                            proxy.scrollTo(anchor, anchor: .top)
                        }
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        sync.requestSyncFromPhone()
                    } label: {
                        if sync.syncState == .syncing {
                            ProgressView()
                                .tint(.white)
                                .scaleEffect(0.75)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.white)
                        }
                    }
                    .disabled(sync.syncState == .syncing)
                    .accessibilityLabel("Sincronizar com o iPhone")
                    .accessibilityIdentifier("watch.toolbar.sync")
                }

                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: WatchDestination.quickCheckIn) {
                        Image(systemName: "list.clipboard")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                    .accessibilityLabel("Check-in Rápido")
                    .accessibilityIdentifier("watch.toolbar.checkin")
                }
            }
            .containerBackground(for: .navigation) {
                WatchAmbientBackground(accent: dashboardAmbientAccent, topOpacity: 0.20)
            }
            .navigationDestination(for: WatchDestination.self) { destination in
                switch destination {
                case .batteryDetail:
                    WatchBatteryDetailView()
                case .stressDetail:
                    WatchStressDetailView()
                case .metricHistory(let metricID):
                    WatchMetricHistoryView(metricID: metricID)
                case .radarDetail:
                    WatchRadarDetailView()
                case .quickCheckIn:
                    WatchQuickCheckInPageView()
                }
            }
        }
        .accessibilityIdentifier("watch.screen.dashboard")
    }

    private var dashboardAmbientAccent: Color {
        guard let snapshot = sync.snapshot, snapshot.hasBiometricData else {
            return WatchTheme.sleep
        }
        return WatchTheme.batteryColor(for: snapshot.batteryLevel)
    }

    // MARK: - Cabeçalho de Data + Micro-selo condicional

    private var headerRow: some View {
        HStack(alignment: .center, spacing: 6) {
            Text(shortDateTitle)
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .foregroundStyle(WatchTheme.textPrimary)
                .lineLimit(1)

            Spacer(minLength: 4)

            if let snapshot = sync.snapshot {
                if sync.isPhoneOffline && sync.lastSyncedAt != nil {
                    WatchOfflineMicroBadge()
                } else if snapshot.isCalibrating {
                    microStatusBadge(
                        icon: "hourglass",
                        text: snapshot.calibrationProgressText ?? "Calibrando",
                        tint: WatchTheme.drain
                    )
                }
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
    }

    private var shortDateTitle: String {
        let date: Date
        if let key = sync.snapshot?.dayKey, let parsed = Self.dayKeyFormatter.date(from: key) {
            date = parsed
        } else {
            date = Date()
        }
        if Calendar.current.isDateInToday(date) && sync.snapshot?.isMock != true {
            return "Hoje"
        }
        return Self.shortDateFormatter.string(from: date).replacingOccurrences(of: ".", with: "")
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
        f.dateFormat = "d 'de' MMM"
        return f
    }()

    private func microStatusBadge(icon: String, text: String, tint: Color) -> some View {
        HStack(spacing: 3) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .semibold))
            Text(text)
                .font(.system(size: 10, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Capsule(style: .continuous).fill(tint.opacity(0.16)))
        .overlay(Capsule(style: .continuous).strokeBorder(tint.opacity(0.32), lineWidth: 0.6))
    }

    // MARK: - Seção 1: Trio de Anéis Hero (42mm — 100% visível na abertura)

    private func heroRingsSection(_ s: WatchSyncSnapshot) -> some View {
        let stressValue = s.currentStress
        let stressProgress = stressValue.map { Double($0) / 100.0 } ?? 0
        let stressRingAccent = Color(hex: 0xFF9F0A)

        let batteryProgress = s.hasBiometricData ? Double(s.batteryLevel) / 100.0 : 0
        let batteryColor = s.hasBiometricData ? WatchTheme.batteryColor(for: s.batteryLevel) : WatchTheme.textSecondary

        let sleepProgress = s.sleepScore.map { Double($0) / 100.0 } ?? 0

        return HStack(alignment: .center, spacing: 6) {
            NavigationLink(value: WatchDestination.stressDetail) {
                heroRingItem(
                    valueText: stressValue.map(String.init) ?? "--",
                    progress: stressProgress,
                    diameter: 48,
                    lineWidth: 5.5,
                    fontSize: 16,
                    gradient: AngularGradient(
                        colors: [Color(hex: 0xFF9F0A), Color(hex: 0xFF6B4A), Color(hex: 0xFFB340)],
                        center: .center
                    ),
                    accent: stressRingAccent,
                    symbol: "flame.fill",
                    caption: "Stress"
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Stress \(stressValue.map(String.init) ?? "sem leitura")")
            .accessibilityIdentifier("watch.ring.stress")

            NavigationLink(value: WatchDestination.batteryDetail) {
                heroRingItem(
                    valueText: s.hasBiometricData ? "\(s.batteryLevel)" : "--",
                    progress: batteryProgress,
                    diameter: 60,
                    lineWidth: 6.5,
                    fontSize: 21,
                    gradient: WatchTheme.batteryArcGradient(for: s.batteryLevel),
                    accent: batteryColor,
                    symbol: "bolt.fill",
                    caption: "Bateria",
                    isPrimary: true
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Bateria Corporal \(s.hasBiometricData ? "\(s.batteryLevel) de 100" : "sem leitura")")
            .accessibilityIdentifier("watch.ring.battery")

            NavigationLink(value: WatchDestination.metricHistory(WatchMetricHistory.sleepID)) {
                heroRingItem(
                    valueText: s.sleepScore.map(String.init) ?? "--",
                    progress: sleepProgress,
                    diameter: 48,
                    lineWidth: 5.5,
                    fontSize: 16,
                    gradient: AngularGradient(
                        colors: [WatchTheme.vitalsIndigo, WatchTheme.sleep, Color(hex: 0x7DD3FC)],
                        center: .center
                    ),
                    accent: WatchTheme.sleep,
                    symbol: "moon.fill",
                    caption: "Sono"
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Sono \(s.sleepScore.map { "\($0) pontos" } ?? "sem leitura")")
            .accessibilityIdentifier("watch.ring.sleep")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 2)
    }

    private func heroRingItem(
        valueText: String,
        progress: Double,
        diameter: CGFloat,
        lineWidth: CGFloat,
        fontSize: CGFloat,
        gradient: AngularGradient,
        accent: Color,
        symbol: String,
        caption: String,
        isPrimary: Bool = false
    ) -> some View {
        let clamped = max(0, min(1, progress))
        return VStack(spacing: 4) {
            ZStack {
                if isEightBit {
                    WatchPixelHPRingView(
                        progress: clamped,
                        activeColor: accent,
                        thickness: lineWidth,
                        segmentCount: 12
                    )
                } else if isPitWall {
                    WatchPitWallMiniTachRingView(
                        progress: clamped,
                        activeColor: accent,
                        thickness: lineWidth
                    )
                } else if isSolarpunk {
                    WatchSolarpunkMiniRingView(
                        progress: clamped,
                        activeColor: accent,
                        thickness: lineWidth
                    )
                } else if isArtDeco {
                    WatchArtDecoMiniRingView(
                        progress: clamped,
                        activeColor: accent,
                        thickness: lineWidth
                    )
                } else {
                    Circle()
                        .stroke(Color.white.opacity(0.13), lineWidth: lineWidth)

                    if clamped > 0 {
                        Circle()
                            .trim(from: 0, to: max(0.03, clamped))
                            .stroke(
                                gradient,
                                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .shadow(color: accent.opacity(isPrimary ? 0.35 : 0.22), radius: isPrimary ? 5 : 3)
                    }
                }

                Text(valueText)
                    .font(
                        isEightBit
                            ? WatchTheme.pixelNumberFont(size: isPrimary ? 15 : 11.5, relativeTo: .headline)
                            : (isPitWall
                                ? WatchTheme.pitWallMonoFont(size: isPrimary ? 19 : 14.5, weight: .bold)
                                : .system(size: fontSize, weight: .bold, design: .rounded))
                    )
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(WatchTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
            }
            .frame(width: diameter, height: diameter)

            HStack(spacing: 2) {
                Image(systemName: symbol)
                    .font(.system(size: isPrimary ? 9.5 : 8.5, weight: .semibold))
                    .foregroundStyle(accent)
                Text(caption)
                    .font(.system(size: isPrimary ? 10 : 9.5, weight: isPrimary ? .semibold : .medium))
                    .foregroundStyle(isPrimary ? WatchTheme.textPrimary : WatchTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    // MARK: - Seção 2: Cartão Unificado "Stress & Energia"

    private func stressEnergyCard(_ s: WatchSyncSnapshot) -> some View {
        let batteryColor = s.hasBiometricData ? WatchTheme.batteryColor(for: s.batteryLevel, isEightBit: isEightBit) : WatchTheme.textSecondary
        let shape = RoundedRectangle(cornerRadius: isEightBit ? 0 : WatchTheme.Radius.heroCard, style: .continuous)

        return NavigationLink(value: WatchDestination.stressDetail) {
            VStack(spacing: 9) {
                // Metade superior: Gauge semicircular segmentado (esquerda) + Méd/Pico (direita)
                HStack(alignment: .center, spacing: 8) {
                    WatchSegmentedStressGauge(
                        value: s.currentStress,
                        size: 76
                    )

                    VStack(alignment: .leading, spacing: 6) {
                        stressMiniMetric(
                            symbol: "chart.bar.fill",
                            symbolColor: WatchTheme.sleep,
                            label: "Méd",
                            value: s.averageStress.map(String.init) ?? "--"
                        )
                        stressMiniMetric(
                            symbol: "flame.fill",
                            symbolColor: WatchTheme.drain,
                            label: "Pico",
                            value: s.highestStress.map(String.init) ?? "--"
                        )
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                Rectangle()
                    .fill(isEightBit ? WatchTheme.eightBitBorder : Color.white.opacity(0.08))
                    .frame(height: isEightBit ? 1 : 0.5)

                // Metade inferior: Barra de Energia / Bateria com 16 barrinhas segmentadas
                HStack(spacing: 5) {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(batteryColor)

                    segmentedEnergyBar(
                        level: s.hasBiometricData ? s.batteryLevel : 0,
                        tint: batteryColor
                    )

                    Text(s.hasBiometricData ? "\(s.batteryLevel)" : "--")
                        .font(
                            isEightBit
                                ? WatchTheme.pixelNumberFont(size: 11.5, relativeTo: .footnote)
                                : .system(size: 13, weight: .bold, design: .rounded)
                        )
                        .monospacedDigit()
                        .foregroundStyle(WatchTheme.textPrimary)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background {
                if isEightBit {
                    shape.fill(WatchTheme.eightBitSurface)
                } else if isPitWall {
                    WatchChamferedRectangle(cut: 6).fill(WatchTheme.pitWallSurface)
                } else if isSolarpunk {
                    shape.fill(WatchTheme.solarpunkSurface)
                } else if isArtDeco {
                    WatchArtDecoSteppedRectangle(step: 4.5).fill(WatchTheme.artDecoSurface)
                } else if isCaliforniaSurf {
                    shape.fill(WatchTheme.californiaSurfSurface)
                } else {
                    shape.fill(Color.white.opacity(0.07))
                }
            }
            .overlay {
                if isEightBit {
                    shape.strokeBorder(WatchTheme.eightBitBorder, lineWidth: 2)
                } else if isPitWall {
                    WatchChamferedRectangle(cut: 6).strokeBorder(WatchTheme.pitWallCyan.opacity(0.35), lineWidth: 0.9)
                } else if isSolarpunk {
                    shape.strokeBorder(WatchTheme.solarpunkBrass.opacity(0.62), lineWidth: 1.2)
                } else if isArtDeco {
                    WatchArtDecoSteppedRectangle(step: 4.5).strokeBorder(WatchTheme.artDecoGold.opacity(0.72), lineWidth: 1.0)
                } else if isCaliforniaSurf {
                    shape.strokeBorder(WatchTheme.californiaSurfOrange.opacity(0.62), lineWidth: 1.2)
                } else {
                    shape.strokeBorder(Color.white.opacity(0.11), lineWidth: 0.75)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Stress e Energia")
        .accessibilityIdentifier("watch.card.stressEnergy")
    }

    private func stressMiniMetric(symbol: String, symbolColor: Color, label: String, value: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(symbolColor)
                .frame(width: 12)
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(WatchTheme.textSecondary)
                .lineLimit(1)
            Spacer(minLength: 2)
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(WatchTheme.textPrimary)
                .lineLimit(1)
        }
    }

    private func segmentedEnergyBar(level: Int, tint: Color) -> some View {
        let totalSegments = 16
        let filledCount = level > 0
            ? max(1, min(totalSegments, Int((Double(level) / 100.0 * Double(totalSegments)).rounded())))
            : 0

        return HStack(spacing: 2) {
            ForEach(0..<totalSegments, id: \.self) { index in
                if isEightBit {
                    Rectangle()
                        .fill(index < filledCount ? tint : WatchTheme.eightBitSurfaceElevated)
                        .frame(maxWidth: .infinity)
                        .frame(height: 11)
                        .overlay(Rectangle().strokeBorder(WatchTheme.eightBitOutline, lineWidth: 0.75))
                } else {
                    Capsule(style: .continuous)
                        .fill(index < filledCount ? tint : Color.white.opacity(0.14))
                        .frame(maxWidth: .infinity)
                        .frame(height: 11)
                }
            }
        }
    }

    // MARK: - Seção 3: Monitor de Saúde (Grade 2 Colunas Interativa)

    private var monitorColumns: [GridItem] {
        if dynamicTypeSize >= .xxxLarge {
            return [GridItem(.flexible())]
        }
        return [
            GridItem(.flexible(), spacing: 6),
            GridItem(.flexible(), spacing: 6)
        ]
    }

    private func healthMonitorSection(_ s: WatchSyncSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Monitor de Saúde")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(WatchTheme.textSecondary)
                .padding(.horizontal, 2)
                .accessibilityAddTraits(.isHeader)

            LazyVGrid(columns: monitorColumns, spacing: 6) {
                // 1. Respiração
                NavigationLink(value: WatchDestination.metricHistory(WatchMetricHistory.respiratoryRateID)) {
                    monitorCard(
                        icon: "lungs.fill",
                        iconTint: WatchTheme.workout,
                        dotColor: dotColor(for: s, metricID: WatchMetricHistory.respiratoryRateID, hasData: s.respiratoryRateBrpm != nil),
                        title: "Respiração",
                        value: s.respiratoryRateBrpm.map { String(format: "%.1f", $0) } ?? "--",
                        unit: s.respiratoryRateBrpm != nil ? "rpm" : nil
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch.monitor.respiratoryRate")

                // 2. FC Noturna
                NavigationLink(value: WatchDestination.metricHistory(WatchMetricHistory.restingHRID)) {
                    let hr = s.nocturnalLowestHRBpm ?? s.restingHRBpm
                    monitorCard(
                        icon: "heart.fill",
                        iconTint: WatchTheme.heart,
                        dotColor: dotColor(for: s, metricID: WatchMetricHistory.restingHRID, hasData: hr != nil),
                        title: "FC Noturna",
                        value: hr.map { String(format: "%.1f", $0) } ?? "--",
                        unit: hr != nil ? "bpm" : nil
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch.monitor.restingHR")

                // 3. VFC (explicitamente VFC (RMSSD) ou VFC (SDNN))
                NavigationLink(value: WatchDestination.metricHistory(WatchMetricHistory.hrvID)) {
                    monitorCard(
                        icon: "waveform.path.ecg",
                        iconTint: WatchTheme.hrv,
                        dotColor: dotColor(for: s, metricID: WatchMetricHistory.hrvID, hasData: s.hrvValueMs != nil),
                        title: s.hrvLabel,
                        value: s.hrvValueMs.map { String(format: "%.1f", $0) } ?? "--",
                        unit: s.hrvValueMs != nil ? "ms" : nil
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch.monitor.hrv")

                // 4. Temp. Pulso
                NavigationLink(value: WatchDestination.metricHistory(WatchMetricHistory.wristTempID)) {
                    let tempDisplay = wristTempDisplay(for: s)
                    monitorCard(
                        icon: "thermometer.medium",
                        iconTint: WatchTheme.drain,
                        dotColor: dotColor(for: s, metricID: WatchMetricHistory.wristTempID, hasData: tempDisplay.hasData),
                        title: "Temp. Pulso",
                        value: tempDisplay.value,
                        unit: tempDisplay.hasData ? "°C" : nil
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch.monitor.wristTemp")

                // 5. Sono
                NavigationLink(value: WatchDestination.metricHistory(WatchMetricHistory.sleepID)) {
                    let hasSleep = s.sleepScore != nil || (s.formattedSleepDuration != "0h 00m" && !s.formattedSleepDuration.isEmpty)
                    monitorCard(
                        icon: "moon.zzz.fill",
                        iconTint: WatchTheme.sleep,
                        dotColor: dotColor(for: s, metricID: WatchMetricHistory.sleepID, hasData: hasSleep),
                        title: "Sono",
                        value: hasSleep ? s.formattedSleepDuration : "--",
                        unit: nil
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch.monitor.sleep")

                // 6. Radar Fisiológico
                NavigationLink(value: WatchDestination.radarDetail) {
                    let measured = s.radarCells.filter(\.hasData).count
                    let total = max(s.radarCells.count, 4)
                    let radarDot = s.radarStatusIsElevated ? WatchTheme.drain : WatchTheme.charge
                    monitorCard(
                        icon: "dot.radiowaves.left.and.right",
                        iconTint: radarDot,
                        dotColor: measured > 0 ? radarDot : WatchTheme.textTertiary,
                        title: "Radar",
                        value: s.radarStatusIsElevated ? "Atenção" : "\(measured)/\(total)",
                        unit: s.radarStatusIsElevated ? nil : "ok"
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch.monitor.radar")
            }
        }
    }

    private func wristTempDisplay(for s: WatchSyncSnapshot) -> (value: String, hasData: Bool) {
        if let absT = s.wristTempCelsius {
            return (String(format: "%.1f", absT), true)
        }
        if let deltaT = s.wristTempDeltaCelsius {
            return (String(format: "%+.1f", deltaT), true)
        }
        return ("--", false)
    }

    private func dotColor(for s: WatchSyncSnapshot, metricID: String, hasData: Bool) -> Color {
        guard hasData else { return WatchTheme.textTertiary }
        if let history = s.history(for: metricID) {
            return WatchTheme.statusColor(for: history.statusToneRaw)
        }
        return WatchTheme.charge
    }

    private func monitorCard(
        icon: String,
        iconTint: Color,
        dotColor: Color,
        title: String,
        value: String,
        unit: String?
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: isEightBit ? 0 : 14, style: .continuous)
        return VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .center, spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(iconTint)
                Spacer(minLength: 2)
                RoundedRectangle(cornerRadius: isEightBit ? 0 : 99, style: .continuous)
                    .fill(dotColor)
                    .frame(width: 7, height: 7)
                    .shadow(color: isEightBit ? .clear : dotColor.opacity(0.45), radius: 2.5)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(WatchTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)

                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value)
                        .font(
                            isEightBit
                                ? WatchTheme.pixelNumberFont(size: 13, relativeTo: .callout)
                                : (isPitWall
                                    ? WatchTheme.pitWallMonoFont(size: 14, weight: .bold)
                                    : .system(.callout, design: .rounded).weight(.bold))
                        )
                        .monospacedDigit()
                        .foregroundStyle(WatchTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                    if let unit {
                        Text(unit)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(WatchTheme.textSecondary)
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if isEightBit {
                shape.fill(WatchTheme.eightBitSurface)
            } else if isPitWall {
                WatchChamferedRectangle(cut: 5).fill(WatchTheme.pitWallSurface)
            } else if isSolarpunk {
                shape.fill(WatchTheme.solarpunkSurface)
            } else if isArtDeco {
                WatchArtDecoSteppedRectangle(step: 4).fill(WatchTheme.artDecoSurface)
            } else if isCaliforniaSurf {
                shape.fill(WatchTheme.californiaSurfSurface)
            } else {
                shape.fill(Color.white.opacity(0.07))
            }
        }
        .overlay {
            if isEightBit {
                shape.strokeBorder(WatchTheme.eightBitBorder, lineWidth: 2)
            } else if isPitWall {
                WatchChamferedRectangle(cut: 5).strokeBorder(WatchTheme.pitWallCyan.opacity(0.30), lineWidth: 0.9)
            } else if isSolarpunk {
                shape.strokeBorder(WatchTheme.solarpunkBrass.opacity(0.60), lineWidth: 1.2)
            } else if isArtDeco {
                WatchArtDecoSteppedRectangle(step: 4).strokeBorder(WatchTheme.artDecoGold.opacity(0.70), lineWidth: 1.0)
            } else if isCaliforniaSurf {
                shape.strokeBorder(WatchTheme.californiaSurfOrange.opacity(0.60), lineWidth: 1.2)
            } else {
                shape.strokeBorder(Color.white.opacity(0.11), lineWidth: 0.75)
            }
        }
        .contentShape(shape)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Rodapé

    private var footerSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            WatchSyncFooter(showRefreshButton: false)
            Text("Indicadores de bem-estar. Não é diagnóstico médico.")
                .font(.system(size: 10))
                .foregroundStyle(WatchTheme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 2)
    }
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
