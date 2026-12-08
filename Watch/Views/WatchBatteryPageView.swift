import SwiftUI

/// Página 1 — Bateria Corporal v3: arco aberto 270° estilo Bevel, micro-cápsulas ↗/↘,
/// selo de confiança/calibração e Principais Fatores (Top 3).
struct WatchBatteryPageView: View {
    @EnvironmentObject private var sync: WatchSyncManager
    @ScaledMetric(relativeTo: .largeTitle) private var heroNumberSize: CGFloat = 42
    @ScaledMetric(relativeTo: .title) private var ringDiameter = WatchTheme.Metric.ringDiameter
    @ScaledMetric(relativeTo: .title) private var ringLineWidth = WatchTheme.Metric.ringLineWidth

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .center, spacing: WatchTheme.Spacing.m) {
                        WatchOfflineMicroBadge()
                        if let snapshot = sync.snapshot {
                            content(snapshot)
                        } else {
                            WatchWaitingForPhoneView()
                        }
                    }
                    .padding(.horizontal, WatchTheme.Spacing.xs)
                    .padding(.bottom, WatchTheme.Spacing.scrollBottom)
                }
                .onAppear {
                    if let anchor = WatchLaunchOptions.scrollAnchor {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            proxy.scrollTo(anchor, anchor: .top)
                        }
                    }
                }
            }
            .navigationTitle("Bateria")
            .navigationBarTitleDisplayMode(.inline)
        }
        .containerBackground(for: .tabView) {
            WatchAmbientBackground(accent: ambientAccent)
        }
        .accessibilityIdentifier("watch.page.battery")
    }

    private var ambientAccent: Color {
        guard let snapshot = sync.snapshot, snapshot.hasBiometricData else {
            return WatchTheme.sleep
        }
        return WatchTheme.batteryColor(for: snapshot.batteryLevel)
    }

    @ViewBuilder
    private func content(_ s: WatchSyncSnapshot) -> some View {
        let accent = s.hasBiometricData ? WatchTheme.batteryColor(for: s.batteryLevel) : WatchTheme.textSecondary
        let compactHero = s.isCalibrating || sync.isPhoneOffline

        if s.isCalibrating {
            calibrationMicroPill(s)
        }

        heroGauge(s, accent: accent, compact: compactHero)

        deltaRow(s)
            .padding(.top, compactHero ? -6 : -8)

        // Abaixo da dobra (rolando com a Coroa Digital)
        VStack(alignment: .leading, spacing: WatchTheme.Spacing.m) {
            if s.isCalibrating {
                calibrationDetailCard(s)
            } else {
                confidenceRow(s)
            }

            if !s.topContributors.isEmpty {
                contributorsSection(s.topContributors)
                    .id("factors")
            }

            WatchSyncFooter(showRefreshButton: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, WatchTheme.Spacing.xs)
    }

    // MARK: - Hero Gauge 270°

    private func heroGauge(_ s: WatchSyncSnapshot, accent: Color, compact: Bool) -> some View {
        let baseDiameter = compact ? min(ringDiameter, 100) : ringDiameter
        let diameter = min(baseDiameter, WatchTheme.Metric.ringMaxDiameter)
        let lineWidth = min(max(ringLineWidth, 12), diameter * 0.13)
        let progress = s.hasBiometricData ? max(0.03, min(1.0, Double(s.batteryLevel) / 100.0)) : 0
        let numberSize = min(heroNumberSize, compact ? 38 : 42)
        let statusLabel = s.hasBiometricData ? WatchTheme.batteryStatusLabel(for: s.batteryLevel) : "Sem dados"

        return ZStack {
            // Trilho translúcido (arco aberto de 270°)
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(
                    WatchTheme.trackFill,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(135))

            // Arco preenchido com gradiente angular semântico + brilho suave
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

            // Centro do gauge: número gigante + estado dinâmico colorido
            VStack(spacing: -2) {
                Text(s.hasBiometricData ? "\(s.batteryLevel)" : "--")
                    .font(.system(size: numberSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(WatchTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Text(statusLabel)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .padding(.horizontal, lineWidth + 4)
            .offset(y: -2)
        }
        .frame(width: diameter, height: diameter)
        .padding(.top, compact ? 0 : 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bateria Corporal")
        .accessibilityValue(s.hasBiometricData ? "\(s.batteryLevel) de 100, \(statusLabel)" : "Sem dados")
    }

    // MARK: - Micro-cápsulas ↗ Carga / ↘ Dreno

    private func deltaRow(_ s: WatchSyncSnapshot) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: WatchTheme.Spacing.s) {
                deltaCapsule(
                    symbol: "arrow.up.right",
                    value: "+\(s.batteryCharged)",
                    tint: WatchTheme.charge,
                    accessibilityLabel: "Carga +\(s.batteryCharged)"
                )
                deltaCapsule(
                    symbol: "arrow.down.right",
                    value: "-\(s.batteryDrained)",
                    tint: WatchTheme.drain,
                    accessibilityLabel: "Dreno -\(s.batteryDrained)"
                )
            }
            VStack(spacing: WatchTheme.Spacing.xs) {
                deltaCapsule(
                    symbol: "arrow.up.right",
                    value: "+\(s.batteryCharged)",
                    tint: WatchTheme.charge,
                    accessibilityLabel: "Carga +\(s.batteryCharged)"
                )
                deltaCapsule(
                    symbol: "arrow.down.right",
                    value: "-\(s.batteryDrained)",
                    tint: WatchTheme.drain,
                    accessibilityLabel: "Dreno -\(s.batteryDrained)"
                )
            }
        }
    }

    private func deltaCapsule(
        symbol: String,
        value: String,
        tint: Color,
        accessibilityLabel: String
    ) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.caption2.weight(.bold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(tint)
            Text(value)
                .font(.system(.footnote, design: .rounded).weight(.bold))
                .monospacedDigit()
                .contentTransition(.numericText())
                .foregroundStyle(tint)
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule(style: .continuous)
                .fill(WatchTheme.glassFill)
                .overlay(Capsule(style: .continuous).fill(tint.opacity(0.10)))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(tint.opacity(0.30), lineWidth: WatchTheme.glassStrokeWidth)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    // MARK: - Confiança & Calibração

    private func calibrationMicroPill(_ s: WatchSyncSnapshot) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "hourglass")
                .font(.caption2.weight(.semibold))
                .symbolRenderingMode(.hierarchical)
            Text(s.calibrationProgressText ?? "Calibrando")
                .font(.caption2.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(WatchTheme.drain)
        .padding(.horizontal, WatchTheme.Spacing.m)
        .padding(.vertical, 3)
        .background(Capsule(style: .continuous).fill(WatchTheme.drain.opacity(0.18)))
        .overlay(Capsule(style: .continuous).strokeBorder(WatchTheme.drain.opacity(0.36), lineWidth: WatchTheme.glassStrokeWidth))
        .accessibilityIdentifier("watch.badge.calibrating")
    }

    private func confidenceRow(_ s: WatchSyncSnapshot) -> some View {
        HStack(spacing: WatchTheme.Spacing.xs) {
            Image(systemName: "checkmark.seal.fill")
                .font(.caption2)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(WatchTheme.sleep)
            Text(s.confidenceBadge)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(WatchTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, WatchTheme.Spacing.m)
        .padding(.vertical, WatchTheme.Spacing.xs)
        .background(Capsule(style: .continuous).fill(WatchTheme.glassFill))
        .overlay(Capsule(style: .continuous).strokeBorder(WatchTheme.glassStroke, lineWidth: WatchTheme.glassStrokeWidth))
    }

    private func calibrationDetailCard(_ s: WatchSyncSnapshot) -> some View {
        WatchCard(tint: WatchTheme.drain) {
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.xs) {
                HStack(spacing: WatchTheme.Spacing.xs) {
                    Image(systemName: "hourglass")
                        .font(.caption2.weight(.semibold))
                        .symbolRenderingMode(.hierarchical)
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
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("watch.badge.calibratingDetail")
    }

    // MARK: - Principais Fatores (Top 3)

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
                Circle()
                    .fill(tint.opacity(0.18))
                Image(systemName: c.symbolName)
                    .font(.caption2.weight(.semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(tint)
            }
            .frame(width: 22, height: 22)

            Text(c.label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(WatchTheme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)

            Text(c.formattedDelta)
                .font(.system(.footnote, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(tint)
                .fixedSize()
        }
        .padding(.vertical, WatchTheme.Spacing.s)
        .accessibilityElement(children: .combine)
    }
}
