import SwiftUI
import WatchKit

/// Check-in rápido no pulso (aberto pelo "+" do topo): Tags em cápsulas 2 colunas + Índice de Hooper (1–7)
/// com micro-barra de progresso e botão principal vibrante "Salvar no Diário".
struct WatchQuickCheckInPageView: View {
    @EnvironmentObject private var sync: WatchSyncManager
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.watchVisualTheme) private var theme

    @State private var selectedTags: [String] = []
    @State private var hooper = HooperCheckIn()
    @State private var hasLoaded = false
    @State private var isDirty = false

    private static let axes: [HooperAxis] = [
        HooperAxis(id: "fatigue", title: "Fadiga", symbol: "flame.fill", keyPath: \.fatigue),
        HooperAxis(id: "stress", title: "Estresse", symbol: "waveform.path.ecg", keyPath: \.stress),
        HooperAxis(id: "soreness", title: "Dor", symbol: "figure.strengthtraining.traditional", keyPath: \.soreness),
        HooperAxis(id: "sleepQuality", title: "Sono", symbol: "bed.double.fill", keyPath: \.sleepQuality)
    ]

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: WatchTheme.Spacing.m) {
                    WatchOfflineMicroBadge()

                    sectionTitle("Tags Rápidas")
                    tagsGrid

                    hooperHeader
                        .id("hooper")
                        .padding(.top, WatchTheme.Spacing.xs)
                    VStack(spacing: WatchTheme.Spacing.s) {
                        ForEach(Self.axes) { axis in
                            hooperRow(axis)
                        }
                    }

                    saveSection
                        .id("save")
                        .padding(.top, WatchTheme.Spacing.xs)

                    WatchSyncFooter(showRefreshButton: false)
                }
                .padding(.horizontal, WatchTheme.Spacing.xs)
                .padding(.bottom, WatchTheme.Spacing.scrollBottom)
            }
            .onAppear {
                loadFromSnapshotIfNeeded()
                if let anchor = WatchLaunchOptions.scrollAnchor {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        proxy.scrollTo(anchor, anchor: .top)
                    }
                }
            }
        }
        .navigationTitle("Check-in")
        .navigationBarTitleDisplayMode(.inline)
        .containerBackground(for: .navigation) {
            WatchAmbientBackground(accent: WatchTheme.checkIn, topOpacity: 0.50)
        }
        .accessibilityIdentifier("watch.page.checkin")
        .onChange(of: sync.snapshot?.journalUpdatedAt) { _, _ in
            // Atualização vinda do iPhone: recarrega só se não houver edição local em andamento.
            if !isDirty { loadFromSnapshot() }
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

    // MARK: - Tags Rápidas (Grade adaptativa 2 colunas no 42mm)

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(WatchTheme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private var tagColumns: [GridItem] {
        if dynamicTypeSize >= .xxxLarge {
            return [GridItem(.flexible())]
        }
        return [
            GridItem(.flexible(), spacing: WatchTheme.Spacing.s),
            GridItem(.flexible(), spacing: WatchTheme.Spacing.s)
        ]
    }

    private var tagsGrid: some View {
        LazyVGrid(columns: tagColumns, spacing: WatchTheme.Spacing.s) {
            ForEach(HabitTagDefinition.defaultCatalog) { tag in
                tagChip(tag)
            }
        }
    }

    private func tagChip(_ tag: HabitTagDefinition) -> some View {
        let isOn = selectedTags.contains(tag.id)
        let tint = tag.category == .positivo ? WatchTheme.charge : WatchTheme.drain
        let isSingleColumn = dynamicTypeSize >= .xxxLarge

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                if let index = selectedTags.firstIndex(of: tag.id) {
                    selectedTags.remove(at: index)
                } else {
                    selectedTags.append(tag.id)
                }
                isDirty = true
            }
            WKInterfaceDevice.current().play(.click)
        } label: {
            Group {
                if isSingleColumn {
                    HStack(spacing: WatchTheme.Spacing.s) {
                        Image(systemName: isOn ? "checkmark.circle.fill" : tag.symbolName)
                            .font(.caption.weight(.semibold))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(isOn ? tint : WatchTheme.textSecondary)
                        Text(tag.title)
                            .font(.footnote.weight(isOn ? .semibold : .medium))
                            .foregroundStyle(WatchTheme.textPrimary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, WatchTheme.Spacing.l)
                    .padding(.vertical, WatchTheme.Spacing.s)
                } else {
                    VStack(spacing: 2) {
                        Image(systemName: isOn ? "checkmark.circle.fill" : tag.symbolName)
                            .font(.caption2.weight(.semibold))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(isOn ? tint : WatchTheme.textSecondary)
                        Text(compactTagTitle(tag))
                            .font(.caption2.weight(isOn ? .semibold : .medium))
                            .foregroundStyle(WatchTheme.textPrimary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.76)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, WatchTheme.Spacing.m)
                    .padding(.vertical, WatchTheme.Spacing.s)
                }
            }
            .frame(maxWidth: .infinity, minHeight: WatchTheme.Metric.minTapTarget)
            .background {
                // Brilho só no fundo: no container ele vazava para o texto (fundo translúcido) e custava render extra.
                Capsule(style: .continuous)
                    .fill(isOn ? tint.opacity(0.26) : WatchTheme.glassFill)
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(
                                isOn ? tint.opacity(0.88) : WatchTheme.glassStroke,
                                lineWidth: isOn ? 1.2 : WatchTheme.glassStrokeWidth
                            )
                    )
                    .shadow(color: isOn ? tint.opacity(0.28) : .clear, radius: 5, y: 1)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tag.title)
        .accessibilityValue(isOn ? "Marcada" : "Desmarcada")
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier("watch.checkin.tag.\(tag.id)")
    }

    /// Rótulo compacto de 2 colunas para 42mm (zero truncamento `...`, preservando `tag.title` em VoiceOver).
    private func compactTagTitle(_ tag: HabitTagDefinition) -> String {
        switch tag.id {
        case "stretching_mobility": return "Mobilidade"
        case "high_mental_stress": return "Stress mental"
        case "hydration_ok": return "Hidratação"
        case "feeling_sick": return "Mal-estar"
        default: return tag.title
        }
    }

    // MARK: - Índice de Hooper (1–7)

    private var hooperHeader: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: WatchTheme.Spacing.s) {
                sectionTitle("Índice de Hooper")
                Spacer(minLength: 2)
                hooperTotal
            }
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.xs) {
                sectionTitle("Índice de Hooper")
                hooperTotal
            }
        }
    }

    @ViewBuilder
    private var hooperTotal: some View {
        if let total = hooper.totalScore {
            WatchPill(text: "\(total)/28", tint: WatchTheme.checkIn)
                .accessibilityLabel("Soma do Índice de Hooper \(total) de 4 a 28")
        } else {
            Text("4–28")
                .font(.caption2.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(WatchTheme.textTertiary)
        }
    }

    /// O mascote do tema reage à nota (1 ótimo → 7 péssimo).
    static func mood(for value: Int) -> StressZone {
        switch value {
        case ...2: return .great
        case 3...4: return .normal
        case 5...6: return .payAttention
        default: return .overload
        }
    }

    private func hooperRow(_ axis: HooperAxis) -> some View {
        let value = hooper[keyPath: axis.keyPath]
        let color = WatchTheme.hooperColor(for: value)
        let resolver = WatchThemeAssetResolver(visualTheme: theme)
        let fraction = value.map { CGFloat($0) / CGFloat(HooperCheckIn.maxValue) } ?? 0

        return WatchCard(cornerRadius: WatchTheme.Radius.card) {
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.s) {
                HStack(spacing: WatchTheme.Spacing.xs) {
                    Image(systemName: axis.symbol)
                        .font(.caption2.weight(.semibold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(WatchTheme.checkIn)
                    Text(axis.title)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WatchTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 2)
                    Text("1–7")
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(WatchTheme.textTertiary)
                }

                HStack(spacing: WatchTheme.Spacing.s) {
                    stepButton(
                        systemImage: "minus",
                        axis: axis,
                        delta: -1,
                        enabled: (value ?? 0) > HooperCheckIn.minValue
                    )
                    HStack(spacing: WatchTheme.Spacing.xs) {
                        if let zone = value.map({ Self.mood(for: $0) }) {
                            WatchThemedSprite(name: resolver.stressCharacterAsset(for: zone), pixel: resolver.usesPixelInterpolation)
                                .frame(width: 34, height: 38)
                        }
                        Text(value.map(String.init) ?? "–")
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(value == nil ? WatchTheme.textTertiary : color)
                            .fixedSize()
                    }
                    .frame(maxWidth: .infinity)
                    stepButton(
                        systemImage: "plus",
                        axis: axis,
                        delta: 1,
                        enabled: (value ?? 0) < HooperCheckIn.maxValue
                    )
                }

                // Micro-barra de progresso (1 verde-menta → 7 coral)
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(WatchTheme.trackFill)
                    Capsule(style: .continuous)
                        .fill(color)
                        .scaleEffect(x: max(fraction, 0.001), y: 1, anchor: .leading)
                        .opacity(value == nil ? 0 : 1)
                }
                .frame(height: 3.5)
                .animation(.spring(response: 0.3, dampingFraction: 0.85), value: value)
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
                .font(.footnote.weight(.bold))
                .frame(minWidth: WatchTheme.Metric.minTapTarget, minHeight: WatchTheme.Metric.minTapTarget)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(enabled ? WatchTheme.textPrimary : WatchTheme.textTertiary)
        .background(
            Circle().fill(enabled ? WatchTheme.glassHighlight : WatchTheme.glassFill)
        )
        .overlay(
            Circle().strokeBorder(WatchTheme.glassStroke, lineWidth: WatchTheme.glassStrokeWidth)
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

    // MARK: - Salvar no Diário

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
                    Image(systemName: "checkmark.circle.fill")
                        .font(.footnote.weight(.semibold))
                        .symbolRenderingMode(.hierarchical)
                    Text("Salvar no Diário")
                        .font(.footnote.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(WatchTheme.textPrimary)
                .frame(maxWidth: .infinity, minHeight: WatchTheme.Metric.minTapTarget)
                .background {
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [WatchTheme.checkIn, WatchTheme.vitalsIndigo],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: WatchTheme.checkIn.opacity(0.35), radius: 6, y: 2)
                }
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(0.26), lineWidth: WatchTheme.glassStrokeWidth)
                )
            }
            .buttonStyle(.plain)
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
                .foregroundStyle(WatchTheme.textTertiary)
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
                .symbolRenderingMode(.hierarchical)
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
