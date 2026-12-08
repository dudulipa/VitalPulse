import SwiftUI

/// Tela Detalhada do Radar Fisiológico (Drill-Down ao tocar no card Radar do Monitor de Saúde).
/// Exibe o status geral e as 4 células (VFC RMSSD/SDNN, FC Noturna, Respiração, Temp. Pulso),
/// cada uma clicável para abrir seu histórico de 14 dias.
struct WatchRadarDetailView: View {
    @EnvironmentObject private var sync: WatchSyncManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if let snapshot = sync.snapshot {
                    content(snapshot)
                } else {
                    WatchWaitingForPhoneView()
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 18)
        }
        .navigationTitle("Radar")
        .navigationBarTitleDisplayMode(.inline)
        .containerBackground(for: .navigation) {
            WatchAmbientBackground(accent: ambientAccent, topOpacity: 0.22)
        }
        .accessibilityIdentifier("watch.screen.radarDetail")
    }

    private var ambientAccent: Color {
        sync.snapshot?.radarStatusIsElevated == true ? WatchTheme.drain : WatchTheme.charge
    }

    @ViewBuilder
    private func content(_ s: WatchSyncSnapshot) -> some View {
        let radarTint = s.radarStatusIsElevated ? WatchTheme.drain : WatchTheme.charge

        HStack(alignment: .center, spacing: 6) {
            Text("Radar Fisiológico")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(WatchTheme.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 4)
            WatchPill(
                text: s.radarStatusIsElevated ? "Atenção • \(s.radarConsecutiveNights)n" : "Estável",
                tint: radarTint
            )
        }
        .padding(.horizontal, 2)

        if let headline = s.radarHeadline, s.radarStatusIsElevated {
            Text(headline)
                .font(.caption2)
                .foregroundStyle(WatchTheme.drain)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 2)
        }

        VStack(spacing: 6) {
            ForEach(s.radarCells) { cell in
                NavigationLink(value: WatchDestination.metricHistory(historyMetricID(for: cell.id))) {
                    radarCellRow(cell)
                }
                .buttonStyle(.plain)
            }
        }

        Text("Indicadores de bem-estar comparados à sua faixa pessoal. Não é diagnóstico médico.")
            .font(.system(size: 10))
            .foregroundStyle(WatchTheme.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 2)
    }

    private func historyMetricID(for cellID: String) -> String {
        switch cellID {
        case WatchRadarCell.hrvID: return WatchMetricHistory.hrvID
        case WatchRadarCell.nocturnalHRID: return WatchMetricHistory.restingHRID
        case WatchRadarCell.respiratoryID: return WatchMetricHistory.respiratoryRateID
        case WatchRadarCell.wristTemperatureID: return WatchMetricHistory.wristTempID
        default: return WatchMetricHistory.hrvID
        }
    }

    private func radarCellRow(_ cell: WatchRadarCell) -> some View {
        let tint: Color = !cell.hasData
            ? WatchTheme.textTertiary
            : (cell.isDeviating ? WatchTheme.drain : WatchTheme.charge)

        return HStack(spacing: WatchTheme.Spacing.m) {
            Capsule(style: .continuous)
                .fill(tint)
                .frame(width: 3)
                .padding(.vertical, 2)

            VStack(alignment: .leading, spacing: 1) {
                Text(cell.title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(WatchTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(cell.statusText)
                    .font(.system(size: 10))
                    .foregroundStyle(tint)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(cell.hasData ? cell.valueText : "--")
                .font(.system(.footnote, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(WatchTheme.textPrimary)
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .watchGlassCard(cornerRadius: WatchTheme.Radius.pill)
        .accessibilityElement(children: .combine)
    }
}
