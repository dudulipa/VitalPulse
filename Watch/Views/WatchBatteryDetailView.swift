import SwiftUI

/// Tela Detalhada de Bateria Corporal (Drill-Down ao tocar no anel central da tela inicial).
/// Exibe arco aberto 270°, +Carga / -Dreno, Confiança/Calibração, Top 3 Fatores e histórico de 14 dias.
struct WatchBatteryDetailView: View {
    @EnvironmentObject private var sync: WatchSyncManager
    @Environment(\.watchEightBitTheme) private var isEightBit
    @Environment(\.watchVisualTheme) private var visualTheme
    @ScaledMetric(relativeTo: .largeTitle) private var heroNumberSize: CGFloat = 40
    @ScaledMetric(relativeTo: .title) private var ringDiameter = WatchTheme.Metric.ringDiameter
    @ScaledMetric(relativeTo: .title) private var ringLineWidth = WatchTheme.Metric.ringLineWidth

    private var isPitWall: Bool { visualTheme == .pitWall }
    private var isSolarpunk: Bool { visualTheme == .solarpunk }
    private var isArtDeco: Bool { visualTheme == .artDeco }
    private var isCaliforniaSurf: Bool { visualTheme == .californiaSurf }

    var body: some View {
        ScrollView {
            VStack(alignment: .center, spacing: 10) {
                if let snapshot = sync.snapshot {
                    content(snapshot)
                } else {
                    WatchWaitingForPhoneView()
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 18)
        }
        .navigationTitle(isPitWall ? "ERS // BAT" : (isSolarpunk ? "Bio-Lab" : (isArtDeco ? "1920" : (isCaliforniaSurf ? "Surf" : "Bateria"))))
        .navigationBarTitleDisplayMode(.inline)
        .containerBackground(for: .navigation) {
            WatchAmbientBackground(accent: ambientAccent, topOpacity: 0.24)
        }
        .accessibilityIdentifier("watch.screen.batteryDetail")
    }

    private var ambientAccent: Color {
        guard let snapshot = sync.snapshot, snapshot.hasBiometricData else {
            return WatchTheme.sleep
        }
        return WatchTheme.batteryColor(for: snapshot.batteryLevel)
    }

    @ViewBuilder
    private func content(_ s: WatchSyncSnapshot) -> some View {
        let accent = s.hasBiometricData ? WatchTheme.batteryColor(for: s.batteryLevel, visualTheme: visualTheme) : WatchTheme.textSecondary

        heroGauge(s, accent: accent)

        deltaRow(s)
            .padding(.top, -6)

        VStack(alignment: .leading, spacing: 10) {
            if s.isCalibrating {
                calibrationDetailCard(s)
            } else {
                confidenceRow(s)
            }

            if !s.topContributors.isEmpty {
                contributorsSection(s.topContributors)
            }

            if let batteryHistory = s.history(for: WatchMetricHistory.batteryID) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Últimos 14 dias")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(WatchTheme.textSecondary)
                        .padding(.horizontal, 2)
                    WatchHistoryChartCard(history: batteryHistory, accent: accent, chartHeight: 82)
                }
            }

            WatchSyncFooter(showRefreshButton: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Hero Gauge 270°

    private func heroGauge(_ s: WatchSyncSnapshot, accent: Color) -> some View {
        let diameter = min(ringDiameter, 114)
        return WatchBatteryHeroGauge(
            snapshot: s,
            diameter: diameter,
            lineWidth: min(max(ringLineWidth, 11), diameter * 0.125),
            heroNumberSize: heroNumberSize
        )
    }

    // MARK: - +Carga / -Dreno

    private func deltaRow(_ s: WatchSyncSnapshot) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: WatchTheme.Spacing.s) {
                deltaCapsule(symbol: "arrow.up.right", value: "+\(s.batteryCharged)", tint: WatchTheme.charge)
                deltaCapsule(symbol: "arrow.down.right", value: "-\(s.batteryDrained)", tint: WatchTheme.drain)
            }
            VStack(spacing: WatchTheme.Spacing.xs) {
                deltaCapsule(symbol: "arrow.up.right", value: "+\(s.batteryCharged)", tint: WatchTheme.charge)
                deltaCapsule(symbol: "arrow.down.right", value: "-\(s.batteryDrained)", tint: WatchTheme.drain)
            }
        }
    }

    private func deltaCapsule(symbol: String, value: String, tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.caption2.weight(.bold))
                .foregroundStyle(tint)
            Text(value)
                .font(
                    isEightBit
                        ? WatchTheme.pixelNumberFont(size: 11, relativeTo: .footnote)
                        : (isPitWall
                            ? WatchTheme.pitWallMonoFont(size: 12, weight: .bold)
                            : .system(.footnote, design: .rounded).weight(.bold))
                )
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background {
            if isEightBit {
                Rectangle().fill(WatchTheme.eightBitSurface)
            } else if isPitWall {
                WatchChamferedRectangle(cut: 5)
                    .fill(WatchTheme.pitWallSurface)
            } else if isSolarpunk {
                Capsule(style: .continuous)
                    .fill(WatchTheme.solarpunkSurface)
            } else if isArtDeco {
                WatchArtDecoSteppedRectangle(step: 4)
                    .fill(WatchTheme.artDecoSurface)
            } else if isCaliforniaSurf {
                Capsule(style: .continuous)
                    .fill(WatchTheme.californiaSurfSurface)
            } else {
                Capsule(style: .continuous)
                    .fill(WatchTheme.glassFill)
                    .overlay(Capsule(style: .continuous).fill(tint.opacity(0.10)))
            }
        }
        .overlay {
            if isEightBit {
                Rectangle().strokeBorder(WatchTheme.eightBitBorder, lineWidth: 2)
            } else if isPitWall {
                WatchChamferedRectangle(cut: 5)
                    .strokeBorder(tint.opacity(0.55), lineWidth: 1.0)
            } else if isSolarpunk {
                Capsule(style: .continuous)
                    .strokeBorder(WatchTheme.solarpunkBrass.opacity(0.65), lineWidth: 1.2)
            } else if isArtDeco {
                WatchArtDecoSteppedRectangle(step: 4)
                    .strokeBorder(WatchTheme.artDecoGold.opacity(0.78), lineWidth: 1.0)
            } else if isCaliforniaSurf {
                Capsule(style: .continuous)
                    .strokeBorder(WatchTheme.californiaSurfOrange.opacity(0.65), lineWidth: 1.2)
            } else {
                Capsule(style: .continuous)
                    .strokeBorder(tint.opacity(0.30), lineWidth: WatchTheme.glassStrokeWidth)
            }
        }
    }

    // MARK: - Confiança & Calibração

    private func confidenceRow(_ s: WatchSyncSnapshot) -> some View {
        HStack(spacing: WatchTheme.Spacing.xs) {
            Image(systemName: "checkmark.seal.fill")
                .font(.caption2)
                .foregroundStyle(isEightBit ? Color(hex: WatchTheme.Hex.eightBitCyanSleep) : WatchTheme.sleep)
            Text(s.confidenceBadge)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(WatchTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, WatchTheme.Spacing.m)
        .padding(.vertical, WatchTheme.Spacing.xs)
        .background {
            if isEightBit {
                Rectangle().fill(WatchTheme.eightBitSurface)
            } else if isPitWall {
                WatchChamferedRectangle(cut: 5).fill(WatchTheme.pitWallSurface)
            } else if isSolarpunk {
                Capsule(style: .continuous).fill(WatchTheme.solarpunkSurface)
            } else if isArtDeco {
                WatchArtDecoSteppedRectangle(step: 4).fill(WatchTheme.artDecoSurface)
            } else if isCaliforniaSurf {
                Capsule(style: .continuous).fill(WatchTheme.californiaSurfSurface)
            } else {
                Capsule(style: .continuous).fill(WatchTheme.glassFill)
            }
        }
        .overlay {
            if isEightBit {
                Rectangle().strokeBorder(WatchTheme.eightBitBorder, lineWidth: 2)
            } else if isPitWall {
                WatchChamferedRectangle(cut: 5).strokeBorder(WatchTheme.pitWallCyan.opacity(0.40), lineWidth: 0.9)
            } else if isSolarpunk {
                Capsule(style: .continuous).strokeBorder(WatchTheme.solarpunkBrass.opacity(0.62), lineWidth: 1.2)
            } else if isArtDeco {
                WatchArtDecoSteppedRectangle(step: 4).strokeBorder(WatchTheme.artDecoGold.opacity(0.72), lineWidth: 1.0)
            } else if isCaliforniaSurf {
                Capsule(style: .continuous).strokeBorder(WatchTheme.californiaSurfOrange.opacity(0.62), lineWidth: 1.2)
            } else {
                Capsule(style: .continuous).strokeBorder(WatchTheme.glassStroke, lineWidth: WatchTheme.glassStrokeWidth)
            }
        }
    }

    private func calibrationDetailCard(_ s: WatchSyncSnapshot) -> some View {
        WatchCard(tint: WatchTheme.drain) {
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.xs) {
                HStack(spacing: WatchTheme.Spacing.xs) {
                    Image(systemName: "hourglass")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WatchTheme.drain)
                    Text(s.calibrationProgressText ?? "Calibrando")
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(WatchTheme.drain)
                }
                Text("Valor provisório enquanto sua faixa pessoal é aprendida.")
                    .font(.caption2)
                    .foregroundStyle(WatchTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Top 3 Fatores

    private func contributorsSection(_ contributors: [BatteryContributor]) -> some View {
        VStack(alignment: .leading, spacing: WatchTheme.Spacing.s) {
            Text("Principais Fatores")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(WatchTheme.textSecondary)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 0) {
                ForEach(Array(contributors.enumerated()), id: \.element.id) { index, contributor in
                    contributorRow(contributor)
                    if index < contributors.count - 1 {
                        Rectangle()
                            .fill(Color.white.opacity(0.08))
                            .frame(height: 0.5)
                            .padding(.leading, 30)
                    }
                }
            }
            .padding(.horizontal, WatchTheme.Spacing.m)
            .padding(.vertical, WatchTheme.Spacing.xs)
            .watchGlassCard()
        }
    }

    private func contributorRow(_ c: BatteryContributor) -> some View {
        let tint = c.pointsDelta >= 0 ? WatchTheme.charge : WatchTheme.low
        return HStack(alignment: .center, spacing: WatchTheme.Spacing.m) {
            ZStack {
                Circle().fill(tint.opacity(0.18))
                Image(systemName: c.symbolName)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 22, height: 22)

            Text(c.label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(WatchTheme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)

            Text(c.formattedDelta)
                .font(
                    isEightBit
                        ? WatchTheme.pixelNumberFont(size: 11, relativeTo: .footnote)
                        : (isPitWall
                            ? WatchTheme.pitWallMonoFont(size: 12, weight: .bold)
                            : .system(.footnote, design: .rounded).weight(.bold))
                )
                .monospacedDigit()
                .foregroundStyle(tint)
                .fixedSize()
        }
        .padding(.vertical, WatchTheme.Spacing.s)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Mostrador hero da Bateria Corporal (compartilhado: Página 1 + detalhe)

/// Arco aberto de 270° no estilo do tema ativo: blocos HP (8-Bit), tacômetro (F1), ramos (Solarpunk),
/// sunburst dourado (Art Déco), onda com sol (Califórnia Surf 70) ou anel limpo (temas base).
struct WatchBatteryHeroGauge: View {
    @Environment(\.watchVisualTheme) private var visualTheme

    let snapshot: WatchSyncSnapshot
    var diameter: CGFloat = 114
    var lineWidth: CGFloat = 12.5
    var heroNumberSize: CGFloat = 40

    private var isEightBit: Bool { visualTheme == .eightBit }
    private var isPitWall: Bool { visualTheme == .pitWall }
    private var isSolarpunk: Bool { visualTheme == .solarpunk }
    private var isArtDeco: Bool { visualTheme == .artDeco }
    private var isCaliforniaSurf: Bool { visualTheme == .californiaSurf }

    var body: some View {
        let s = snapshot
        let accent = s.hasBiometricData ? WatchTheme.batteryColor(for: s.batteryLevel, visualTheme: visualTheme) : WatchTheme.textSecondary
        let progress = s.hasBiometricData ? max(0.03, min(1.0, Double(s.batteryLevel) / 100.0)) : 0
        let statusLabel = s.hasBiometricData ? WatchTheme.batteryStatusLabel(for: s.batteryLevel) : "Sem dados"

        ZStack {
            if isEightBit {
                WatchPixelHPBatteryArcView(
                    progress: progress,
                    activeColor: accent,
                    thickness: lineWidth,
                    segmentCount: 16
                )
            } else if isPitWall {
                WatchPitWallTachometerArcView(
                    progress: progress,
                    activeColor: accent,
                    thickness: min(lineWidth, 10.5)
                )
            } else if isSolarpunk {
                WatchSolarpunkBotanicalArcView(
                    progress: progress,
                    activeColor: accent,
                    thickness: min(lineWidth, 11.0)
                )
            } else if isArtDeco {
                WatchArtDecoSunburstArcView(
                    progress: progress,
                    activeColor: accent,
                    thickness: min(lineWidth, 10.5)
                )
            } else if isCaliforniaSurf {
                WatchCaliforniaSurfWaveArcView(
                    progress: progress,
                    activeColor: accent,
                    thickness: min(lineWidth, 10.5)
                )
            } else {
                Circle()
                    .trim(from: 0, to: 0.75)
                    .stroke(
                        WatchTheme.trackFill,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(135))

                if progress > 0 {
                    Circle()
                        .trim(from: 0, to: 0.75 * progress)
                        .stroke(
                            WatchTheme.batteryArcGradient(for: s.batteryLevel),
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                        )
                        .rotationEffect(.degrees(135))
                        .shadow(color: accent.opacity(0.36), radius: 8, x: 0, y: 2)
                }
            }

            VStack(spacing: (isEightBit || isPitWall || isSolarpunk || isArtDeco || isCaliforniaSurf) ? 1 : -2) {
                if isPitWall {
                    Text("ERS")
                        .font(WatchTheme.pitWallMonoFont(size: 8.5, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(WatchTheme.pitWallCyan)
                } else if isSolarpunk {
                    Text("BIO-LAB")
                        .font(.system(size: 8.0, weight: .bold, design: .rounded))
                        .tracking(0.9)
                        .foregroundStyle(WatchTheme.solarpunkBrass)
                } else if isArtDeco {
                    Text("ART DÉCO")
                        .font(.system(size: 6.6, weight: .semibold, design: .serif))
                        .tracking(0.8)
                        .foregroundStyle(WatchTheme.artDecoGold)
                        .offset(y: 2)
                } else if isCaliforniaSurf {
                    Text("SURF REPORT")
                        .font(.system(size: 6.8, weight: .bold, design: .rounded))
                        .tracking(0.4)
                        .foregroundStyle(WatchTheme.californiaSurfMustard)
                        .offset(y: 2)
                }

                Text(s.hasBiometricData ? "\(s.batteryLevel)" : "--")
                    .font(
                        isEightBit
                            ? WatchTheme.pixelNumberFont(size: min(heroNumberSize * 0.70, 28), relativeTo: .title2)
                            : (isPitWall
                                ? WatchTheme.pitWallMonoFont(size: min(heroNumberSize * 0.86, 34), weight: .bold)
                                : (isArtDeco
                                    ? .system(size: min(heroNumberSize * 0.88, 35), weight: .semibold, design: .serif)
                                    : .system(size: min(heroNumberSize * ((isSolarpunk || isCaliforniaSurf) ? 0.88 : 1.0), (isSolarpunk || isCaliforniaSurf) ? 35 : 40), weight: .bold, design: .rounded)))
                    )
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(isArtDeco ? WatchTheme.artDecoIvory : (isSolarpunk ? WatchTheme.solarpunkCream : (isCaliforniaSurf ? WatchTheme.californiaSurfCream : WatchTheme.textPrimary)))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Text(isPitWall ? statusLabel.uppercased() : statusLabel)
                    .font(isPitWall ? WatchTheme.pitWallMonoFont(size: 9.5, weight: .bold) : .caption2.weight(.semibold))
                    .foregroundStyle(accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .padding(.horizontal, lineWidth + 6)
            .offset(y: -2)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bateria Corporal")
        .accessibilityValue(s.hasBiometricData ? "\(s.batteryLevel) de 100, \(statusLabel)" : "Sem dados")
    }
}
