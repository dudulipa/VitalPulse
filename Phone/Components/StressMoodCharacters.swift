import SwiftUI

/// Personagem de Stress do tema ativo.
struct StressPixelCharacterView: View {
    @Environment(\.vitalTheme) private var theme
    let mood: StressMoodLevel
    var size: CGFloat = 128

    var body: some View {
        let resolver = theme.assetResolver
        ThemedSpriteImage(
            name: resolver.stressCharacterAsset(for: mood),
            usesPixelInterpolation: resolver.usesPixelInterpolation
        )
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Carinha de Stress do tema ativo.
struct StressPixelFaceView: View {
    @Environment(\.vitalTheme) private var theme
    let level: StressMatrixLevel
    var size: CGFloat = 18

    var body: some View {
        let resolver = theme.assetResolver
        ThemedSpriteImage(
            name: resolver.stressFaceAsset(for: level),
            usesPixelInterpolation: resolver.usesPixelInterpolation
        )
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Palco: personagem do nível atual, número e palavra

struct StressHeroStageView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.liveUnit) private var unit
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let classification: StressZoneClassification?
    let latestDate: Date?
    let onOpenGuide: () -> Void

    var body: some View {
        let mood = classification?.mood ?? .normal
        let word = classification?.mood.liveWord ?? "Sem leitura"

        Button(action: onOpenGuide) {
            LiveStage(height: 486) {
                LiveCompanion(
                    asset: theme.assetResolver.stressCharacterAsset(for: mood),
                    size: CGSize(width: 372, height: 372),
                    origin: CGPoint(x: 15, y: -2),
                    fade: 300...440,
                    floats: true
                )
                .opacity(classification == nil ? 0.45 : 1)
                .id(mood)
                .transition(.opacity)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: mood)
            } top: {
                HStack {
                    // No alto, e não junto do número: ali ele empurrava a palavra para cima do personagem.
                    SignatureBadge(topic: .stress, accent: theme.accent)
                        .background(theme.background.opacity(0.75), in: theme.pillShape)
                    Spacer(minLength: 0)
                    Image(systemName: "info")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.textPrimary)
                        .frame(width: 36, height: 36)
                        .vitalGlassCircle(interactive: true)
                }
            } bottom: {
                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    LiveHeroNumber(
                        value: classification.map { "\($0.score)" } ?? "--",
                        word: word
                    ) {
                        VStack(alignment: .leading, spacing: 1) {
                            if let name = theme.stressSignatureName(for: mood), classification != nil,
                               name.caseInsensitiveCompare(word) != .orderedSame {
                                Text(name)
                            }
                            Text(timeLabel).monospacedDigit()
                        }
                    }
                    Text(message)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Estado atual de estresse")
        .accessibilityValue(accessibilitySummary)
        .accessibilityHint("Toque para ver a escala completa dos 4 níveis de estresse")
    }

    private var timeLabel: String {
        latestDate.map { "Stress às \(DateFormat.time.string(from: $0))" } ?? "Stress do dia"
    }

    private var message: String {
        classification?.mood.guidanceMessage
            ?? "Use o Apple Watch ao longo do dia para acompanhar seu ritmo autonômico."
    }

    private var accessibilitySummary: String {
        guard let classification else { return "Sem leitura recente. \(message)" }
        let name = theme.stressSignatureName(for: classification.mood).map { ", \($0)" } ?? ""
        return "\(classification.mood.liveWord)\(name), escore \(classification.score) de 100, \(timeLabel). \(message)"
    }
}

// MARK: - Sheet Guia da Escala de Estresse (4 Bonequinhos + 3 Carinhas)

struct StressScaleGuideSheet: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.dismiss) private var dismiss

    let activeMood: StressMoodLevel?

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    Text("A escala de 0 a 100 mede a resposta autonômica fora de treinos usando frequência cardíaca adicional (aHR) e VFC (SDNN).")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(spacing: Theme.Spacing.sm) {
                        ForEach(StressMoodLevel.allCases) { mood in
                            let color = theme.moodColor(for: mood)
                            let isCurrent = (activeMood == mood)

                            HStack(spacing: Theme.Spacing.md) {
                                StressPixelCharacterView(mood: mood, size: 78)
                                    .background { Circle().fill(color.opacity(0.22)) }

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: Theme.Spacing.xs) {
                                        ZoneLabel(
                                            text: theme.stressSignatureName(for: mood) ?? mood.liveWord,
                                            size: 13,
                                            color: color,
                                            alignment: .leading
                                        )
                                        Spacer(minLength: 4)
                                        Text(mood.rangeLabel)
                                            .vitalFont(.microBold)
                                            .foregroundStyle(color)
                                            .monospacedDigit()
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(color.opacity(0.14), in: theme.pillShape)
                                    }

                                    Text(mood.guidanceMessage)
                                        .font(Theme.Typography.caption)
                                        .foregroundStyle(theme.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .vitalCard(
                                .plain(border: isCurrent ? color.opacity(0.65) : nil, lineWidth: isCurrent ? 1.5 : 0.75),
                                padding: Theme.Spacing.sm,
                                cornerRadius: 20
                            )
                        }
                    }

                    // Legenda resumida das 3 carinhas da matriz de 2h
                    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                        Text("Matriz de 2 horas e Distribuição")
                            .vitalFont(.sectionHeader)
                            .foregroundStyle(theme.textPrimary)

                        HStack(spacing: Theme.Spacing.xs) {
                            ForEach(StressMatrixLevel.allCases) { level in
                                let color = theme.matrixColor(for: level)
                                VStack(spacing: 6) {
                                    StressPixelFaceView(level: level, size: 28)
                                    ZoneLabel(
                                        text: theme.stressLevelName(for: level),
                                        size: 10,
                                        color: color
                                    )
                                    Text(level.rangeLabel)
                                        .font(Theme.Typography.caption)
                                        .foregroundStyle(theme.textSecondary)
                                        .monospacedDigit()
                                }
                                .frame(maxWidth: .infinity)
                                .vitalCard(horizontalPadding: Theme.Spacing.xxs, verticalPadding: Theme.Spacing.sm, cornerRadius: 16)
                            }
                        }
                    }
                    .padding(.top, Theme.Spacing.xs)
                }
                .padding(Theme.Spacing.md)
            }
            .background(theme.background.ignoresSafeArea())
            .navigationTitle("Escala de Estresse")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    SheetCloseButton { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}
