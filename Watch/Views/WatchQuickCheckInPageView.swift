import SwiftUI
import WatchKit

/// Página 4 — Check-in rápido no pulso: Tags do diário + Índice de Hooper (1–7).
///
/// "Salvar no Diário" grava otimista no cache local, toca `.success` e envia ao iPhone
/// (`sendMessage` quando alcançável, senão fila `transferUserInfo`). Linguagem de bem-estar.
struct WatchQuickCheckInPageView: View {
    @EnvironmentObject private var sync: WatchSyncManager

    @State private var selectedTags: [String] = []
    @State private var hooper = HooperCheckIn()
    @State private var hasLoaded = false
    @State private var isDirty = false

    private static let axes: [HooperAxis] = [
        HooperAxis(id: "fatigue", title: "Fadiga", symbol: "flame.fill", keyPath: \.fatigue),
        HooperAxis(id: "stress", title: "Estresse", symbol: "waveform.path.ecg", keyPath: \.stress),
        HooperAxis(id: "soreness", title: "Dor Muscular", symbol: "figure.strengthtraining.traditional", keyPath: \.soreness),
        HooperAxis(id: "sleepQuality", title: "Qualidade do Sono", symbol: "bed.double.fill", keyPath: \.sleepQuality)
    ]

    /// CI: `-watchScrollTo <hooper|save>` posiciona a página para capturar as seções inferiores.
    private static let launchScrollAnchor: String? = {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-useMockData"),
              let index = args.firstIndex(of: "-watchScrollTo"),
              args.index(after: index) < args.endIndex else { return nil }
        return args[args.index(after: index)].lowercased()
    }()

    var body: some View {
        ScrollViewReader { proxy in
            scrollContent
                .onAppear {
                    loadFromSnapshotIfNeeded()
                    if let anchor = Self.launchScrollAnchor {
                        // Aguarda o layout da TabView vertical antes de rolar.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            proxy.scrollTo(anchor, anchor: .top)
                        }
                    }
                }
        }
        .containerBackground(WatchTheme.background, for: .tabView)
        .accessibilityIdentifier("watch.page.checkin")
        .onChange(of: sync.snapshot?.journalUpdatedAt) { _, _ in
            // Atualização vinda do iPhone: recarrega só se não houver edição local em andamento.
            if !isDirty { loadFromSnapshot() }
        }
    }

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.m) {
                WatchSyncBanner()
                WatchPageTitle(title: "Check-in", systemImage: "checklist", tint: WatchTheme.sleep)

                sectionTitle("Tags do dia")
                VStack(spacing: WatchTheme.Spacing.xs) {
                    ForEach(HabitTagDefinition.defaultCatalog) { tag in
                        tagButton(tag)
                    }
                }

                hooperHeader
                    .id("hooper")
                VStack(spacing: WatchTheme.Spacing.s) {
                    ForEach(Self.axes) { axis in
                        hooperRow(axis)
                    }
                }

                saveSection
                    .id("save")
            }
            .padding(.horizontal, WatchTheme.Spacing.xs)
        }
    }

    // MARK: - Estado

    private func loadFromSnapshotIfNeeded() {
        guard !hasLoaded else { return }
        hasLoaded = true
        loadFromSnapshot()
    }

    private func loadFromSnapshot() {
        guard let snapshot = sync.snapshot, snapshot.dayKey == sync.checkInDayKey() else {
            selectedTags = []
            hooper = HooperCheckIn()
            return
        }
        selectedTags = snapshot.selectedTagIDs
        hooper = snapshot.hooperCheckIn ?? HooperCheckIn()
    }

    // MARK: - Tags

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(WatchTheme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func tagButton(_ tag: HabitTagDefinition) -> some View {
        let isOn = selectedTags.contains(tag.id)
        let tint = tag.category == .positivo ? WatchTheme.charge : WatchTheme.drain
        return Button {
            if let index = selectedTags.firstIndex(of: tag.id) {
                selectedTags.remove(at: index)
            } else {
                selectedTags.append(tag.id)
            }
            isDirty = true
            WKInterfaceDevice.current().play(.click)
        } label: {
            HStack(alignment: .center, spacing: WatchTheme.Spacing.s) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.body)
                    .foregroundStyle(isOn ? tint : WatchTheme.textSecondary)
                Text(tag.title)
                    .font(.footnote)
                    .foregroundStyle(WatchTheme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, WatchTheme.Spacing.m)
            .padding(.vertical, WatchTheme.Spacing.s)
            .frame(maxWidth: .infinity, minHeight: WatchTheme.Metric.minTapTarget, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: WatchTheme.Radius.pill, style: .continuous)
                    .fill(isOn ? tint.opacity(0.2) : WatchTheme.surface)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tag.title)
        .accessibilityValue(isOn ? "Marcada" : "Desmarcada")
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier("watch.checkin.tag.\(tag.id)")
    }

    // MARK: - Hooper (1–7)

    private var hooperHeader: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: WatchTheme.Spacing.s) {
                sectionTitle("Índice de Hooper")
                Spacer(minLength: 0)
                hooperTotal
            }
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.xxs) {
                sectionTitle("Índice de Hooper")
                hooperTotal
            }
        }
    }

    @ViewBuilder
    private var hooperTotal: some View {
        if let total = hooper.totalScore {
            WatchPill(text: "Soma \(total) (4–28)", tint: WatchTheme.sleep)
                .accessibilityLabel("Soma do Índice de Hooper \(total) de 4 a 28")
        } else {
            Text("1 ótimo • 7 alto")
                .font(.caption2)
                .foregroundStyle(WatchTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func hooperRow(_ axis: HooperAxis) -> some View {
        let value = hooper[keyPath: axis.keyPath]
        return WatchCard {
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.xs) {
                Label {
                    Text(axis.title)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WatchTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: axis.symbol)
                        .font(.caption2)
                        .foregroundStyle(WatchTheme.sleep)
                }
                HStack(spacing: WatchTheme.Spacing.s) {
                    stepButton(systemImage: "minus", axis: axis, delta: -1, enabled: (value ?? 0) > HooperCheckIn.minValue)
                    Text(value.map(String.init) ?? "–")
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(value == nil ? WatchTheme.textSecondary : WatchTheme.textPrimary)
                        .fixedSize()
                        .frame(maxWidth: .infinity)
                    stepButton(systemImage: "plus", axis: axis, delta: 1, enabled: (value ?? 0) < HooperCheckIn.maxValue)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(axis.title)
        .accessibilityValue(value.map { "\($0) de 7" } ?? "Sem resposta")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step(axis, by: 1)
            case .decrement: step(axis, by: -1)
            @unknown default: break
            }
        }
    }

    private func stepButton(systemImage: String, axis: HooperAxis, delta: Int, enabled: Bool) -> some View {
        Button {
            step(axis, by: delta)
        } label: {
            Image(systemName: systemImage)
                .font(.body.weight(.bold))
                .frame(minWidth: WatchTheme.Metric.minTapTarget, minHeight: WatchTheme.Metric.minTapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(enabled ? WatchTheme.textPrimary : WatchTheme.textSecondary.opacity(0.4))
        .background(
            Circle().fill(WatchTheme.surfaceElevated)
        )
        .disabled(!enabled)
        .accessibilityIdentifier("watch.checkin.\(axis.id).\(delta > 0 ? "plus" : "minus")")
    }

    /// `+` a partir de vazio começa em 1 (ótimo); valores sempre presos a 1–7.
    private func step(_ axis: HooperAxis, by delta: Int) {
        let current = hooper[keyPath: axis.keyPath]
        let next: Int
        if let current {
            next = min(HooperCheckIn.maxValue, max(HooperCheckIn.minValue, current + delta))
            guard next != current else { return }
        } else {
            guard delta > 0 else { return }
            next = HooperCheckIn.minValue
        }
        hooper[keyPath: axis.keyPath] = next
        isDirty = true
        WKInterfaceDevice.current().play(.click)
    }

    // MARK: - Salvar

    private var saveSection: some View {
        VStack(alignment: .leading, spacing: WatchTheme.Spacing.xs) {
            Button {
                sync.saveCheckIn(
                    selectedTagIDs: selectedTags,
                    hooper: hooper.isEmpty ? nil : hooper
                )
                isDirty = false
            } label: {
                HStack(spacing: WatchTheme.Spacing.s) {
                    Image(systemName: "square.and.arrow.down.fill")
                    Text("Salvar no Diário")
                        .font(.footnote.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, minHeight: WatchTheme.Metric.minTapTarget)
                .foregroundStyle(WatchTheme.background)
            }
            .buttonStyle(.borderedProminent)
            .tint(WatchTheme.charge.opacity(0.85))
            .accessibilityIdentifier("watch.button.saveCheckIn")

            if let message = sync.checkInDelivery.message {
                deliveryBadge(message)
            } else if isDirty {
                Text("Alterações não salvas")
                    .font(.caption2)
                    .foregroundStyle(WatchTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text("Registro de bem-estar. Não é diagnóstico médico.")
                .font(.caption2)
                .foregroundStyle(WatchTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func deliveryBadge(_ message: String) -> some View {
        let (icon, tint): (String, Color) = {
            switch sync.checkInDelivery {
            case .queued: return ("tray.and.arrow.up.fill", WatchTheme.drain)
            case .sending: return ("arrow.up.circle", WatchTheme.sleep)
            case .delivered: return ("checkmark.circle.fill", WatchTheme.charge)
            case .failed: return ("exclamationmark.triangle.fill", WatchTheme.low)
            case .idle: return ("circle", WatchTheme.textSecondary)
            }
        }()
        return Label {
            Text(message)
                .font(.caption2.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: icon)
                .font(.caption2)
        }
        .foregroundStyle(tint)
        .accessibilityIdentifier("watch.checkin.delivery")
    }
}

private struct HooperAxis: Identifiable {
    let id: String
    let title: String
    let symbol: String
    let keyPath: WritableKeyPath<HooperCheckIn, Int?>
}
