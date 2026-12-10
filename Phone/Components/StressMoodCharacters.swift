import SwiftUI

// MARK: - Sprites Pixel Art 8-Bits (Regra Obrigatória: .interpolation(.none) antes de .resizable())

/// Renderiza um dos 4 bonequinhos 8-bits em pixel art nítido (`stress_char_*`).
struct StressPixelCharacterView: View {
    let mood: StressMoodLevel
    var size: CGFloat = 128

    var body: some View {
        Image(mood.spriteAssetName)
            .interpolation(.none)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Renderiza uma das 3 carinhas circulares 8-bits (`stress_face_low`, `stress_face_normal`, `stress_face_high`).
struct StressPixelFaceView: View {
    let level: StressMatrixLevel
    var size: CGFloat = 18

    var body: some View {
        Image(level.faceAssetName)
            .interpolation(.none)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Wrapper compatível para eventuais chamadas herdadas usando `StressMoodCharacterView`.
struct StressMoodCharacterView: View {
    let mood: StressMoodLevel
    var size: CGFloat = VitalTheme.Layout.moodCharacterSize
    var isActive: Bool = true

    var body: some View {
        StressPixelCharacterView(mood: mood, size: size)
            .opacity(isActive ? 1.0 : 0.45)
            .scaleEffect(isActive ? 1.0 : 0.90)
    }
}

// MARK: - Palco Hero Centralizado com Bonequinho Dinâmico + Glow Ambiente (Sem Caixa Pesada)

struct StressHeroStageView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let classification: StressZoneClassification?
    let latestDate: Date?
    let onOpenGuide: () -> Void

    @State private var isFloatingUp: Bool = false
    @State private var isAuraExpanded: Bool = false

    private var activeMood: StressMoodLevel {
        classification?.mood ?? .normal
    }

    private var accentColor: Color {
        guard let classification else { return theme.textSecondary }
        return theme.moodColor(for: classification.mood)
    }

    var body: some View {
        VStack(spacing: Theme.Spacing.sm) {
            // 1. Personagem Dinâmico Centralizado + Halo em 2 Camadas (toque abre guia dos 4 níveis)
            Button(action: onOpenGuide) {
                ZStack {
                    // Camada externa: aura ampla respirando suavemente
                    Circle()
                        .fill(
                            RadialGradient(
                                stops: [
                                    .init(color: accentColor.opacity(outerAuraCoreOpacity), location: 0.0),
                                    .init(color: accentColor.opacity(outerAuraMidOpacity), location: 0.52),
                                    .init(color: accentColor.opacity(0.0), location: 1.0)
                                ],
                                center: .center,
                                startRadius: 10,
                                endRadius: 112
                            )
                        )
                        .frame(width: 224, height: 224)
                        .scaleEffect(isAuraExpanded ? 1.07 : 0.95)
                        .blur(radius: 10)

                    // Camada interna: núcleo de brilho próximo ao sprite
                    Circle()
                        .fill(
                            RadialGradient(
                                stops: [
                                    .init(color: accentColor.opacity(innerCoreOpacity), location: 0.0),
                                    .init(color: accentColor.opacity(innerMidOpacity), location: 0.58),
                                    .init(color: accentColor.opacity(0.0), location: 1.0)
                                ],
                                center: .center,
                                startRadius: 6,
                                endRadius: 76
                            )
                        )
                        .frame(width: 152, height: 152)

                    // Sprite 8-bits centralizado (128x128pt, pixels 100% nítidos)
                    Group {
                        if let classification {
                            StressPixelCharacterView(mood: classification.mood, size: 128)
                                .id(classification.mood)
                                .transition(
                                    reduceMotion
                                        ? .opacity
                                        : .asymmetric(
                                            insertion: .scale(scale: 0.86).combined(with: .opacity),
                                            removal: .scale(scale: 0.92).combined(with: .opacity)
                                        )
                                )
                        } else {
                            StressPixelCharacterView(mood: .normal, size: 116)
                                .opacity(0.45)
                        }
                    }
                    .offset(y: isFloatingUp ? -3 : 3)
                    .shadow(
                        color: accentColor.opacity(theme.mode == .light ? 0.22 : 0.42),
                        radius: theme.mode == .light ? 12 : 18,
                        x: 0,
                        y: 6
                    )
                }
                .frame(height: 176)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .animation(
                reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.78),
                value: classification?.mood
            )

            // 2. Rótulo 8-Bits em Destaque Colorido
            VStack(spacing: Theme.Spacing.xs) {
                if let classification {
                    PixelLabel(
                        text: classification.mood.pixelTitle,
                        size: 20,
                        color: accentColor,
                        bold: true,
                        tracking: 1.4,
                        glowRadius: theme.mode == .light ? 0 : 10,
                        glowOpacity: theme.mode == .megaDark ? 0.55 : 0.42,
                        relativeTo: .title3
                    )
                    .id("label_\(classification.mood.rawValue)")
                    .transition(.opacity)

                    // 3. Pílula Translúcida Refinada (`58 • 14:00`)
                    scorePill(score: classification.score, date: latestDate, color: accentColor)

                    // 4. Frase Curta de Orientação de Bem-Estar
                    Text(classification.mood.guidanceMessage)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 312)
                        .padding(.top, 2)
                } else {
                    PixelLabel(
                        text: "SEM LEITURA",
                        size: 16,
                        color: theme.textSecondary,
                        bold: true,
                        tracking: 1.2,
                        relativeTo: .headline
                    )
                    Text("Use o Apple Watch ao longo do dia para acompanhar seu ritmo autonômico.")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 300)
                }
            }
        }
        .padding(.top, Theme.Spacing.xxs)
        .padding(.bottom, Theme.Spacing.xs)
        .onAppear {
            startAmbientAnimations()
        }
        .onChange(of: reduceMotion) { _, newValue in
            if newValue {
                isFloatingUp = false
                isAuraExpanded = false
            } else {
                startAmbientAnimations()
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Estado atual de estresse")
        .accessibilityValue(accessibilitySummary)
        .accessibilityHint("Toque para ver a escala completa dos 4 níveis de estresse")
    }

    private func scorePill(score: Int, date: Date?, color: Color) -> some View {
        let timeStr = date.map { $0.formatted(Date.FormatStyle(date: .omitted, time: .shortened)) }
        let pillFill: Color = switch theme.mode {
        case .light: Color.white.opacity(0.76)
        case .darkGray: theme.surfaceElevated.opacity(0.78)
        case .megaDark: theme.surfaceElevated.opacity(0.84)
        }

        return HStack(spacing: Theme.Spacing.xs) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
                .shadow(color: color.opacity(0.65), radius: 4, x: 0, y: 0)

            Text("\(score)")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(theme.textPrimary)
                .monospacedDigit()
                .contentTransition(reduceMotion ? .identity : .numericText())

            if let timeStr, !timeStr.isEmpty {
                Text("•")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary.opacity(0.65))

                Text(timeStr)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.textSecondary)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(pillFill, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(
                    color.opacity(theme.mode == .light ? 0.34 : 0.38),
                    lineWidth: 0.85
                )
        )
        .shadow(
            color: theme.mode == .light ? Color.black.opacity(0.05) : color.opacity(0.14),
            radius: 8,
            x: 0,
            y: 3
        )
    }

    private func startAmbientAnimations() {
        guard !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
            isFloatingUp = true
        }
        withAnimation(.easeInOut(duration: 3.4).repeatForever(autoreverses: true)) {
            isAuraExpanded = true
        }
    }

    private var outerAuraCoreOpacity: Double {
        switch theme.mode {
        case .light: return 0.24
        case .darkGray: return 0.34
        case .megaDark: return 0.40
        }
    }

    private var outerAuraMidOpacity: Double {
        switch theme.mode {
        case .light: return 0.09
        case .darkGray: return 0.14
        case .megaDark: return 0.17
        }
    }

    private var innerCoreOpacity: Double {
        switch theme.mode {
        case .light: return 0.30
        case .darkGray: return 0.42
        case .megaDark: return 0.48
        }
    }

    private var innerMidOpacity: Double {
        switch theme.mode {
        case .light: return 0.10
        case .darkGray: return 0.16
        case .megaDark: return 0.19
        }
    }

    private var accessibilitySummary: String {
        guard let classification else { return "Sem leitura recente" }
        let timeStr = latestDate.map { "às \($0.formatted(Date.FormatStyle(date: .omitted, time: .shortened)))" } ?? ""
        return "\(classification.mood.title), escore \(classification.score) de 100 \(timeStr). \(classification.mood.guidanceMessage)"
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
                                ZStack {
                                    Circle()
                                        .fill(
                                            RadialGradient(
                                                colors: [color.opacity(0.32), color.opacity(0.0)],
                                                center: .center,
                                                startRadius: 2,
                                                endRadius: 34
                                            )
                                        )
                                        .frame(width: 66, height: 66)

                                    StressPixelCharacterView(mood: mood, size: 58)
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: Theme.Spacing.xs) {
                                        PixelLabel(
                                            text: mood.pixelTitle,
                                            size: 13,
                                            color: color,
                                            bold: true,
                                            tracking: 1.0,
                                            alignment: .leading
                                        )
                                        Spacer(minLength: 4)
                                        Text(mood.rangeLabel)
                                            .font(.system(size: 12, weight: .bold, design: .rounded))
                                            .foregroundStyle(color)
                                            .monospacedDigit()
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(color.opacity(0.14), in: Capsule())
                                    }

                                    Text(mood.guidanceMessage)
                                        .font(Theme.Typography.caption)
                                        .foregroundStyle(theme.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .padding(Theme.Spacing.sm)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(theme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(
                                        isCurrent ? color.opacity(0.65) : theme.border,
                                        lineWidth: isCurrent ? 1.5 : 0.75
                                    )
                            )
                        }
                    }

                    // Legenda resumida das 3 carinhas da matriz de 2h
                    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                        Text("Matriz de 2 horas e Distribuição")
                            .font(Theme.Typography.headline)
                            .foregroundStyle(theme.textPrimary)

                        HStack(spacing: Theme.Spacing.xs) {
                            ForEach(StressMatrixLevel.allCases) { level in
                                let color = theme.matrixColor(for: level)
                                VStack(spacing: 6) {
                                    StressPixelFaceView(level: level, size: 28)
                                    PixelLabel(
                                        text: level.pixelTitle,
                                        size: 10,
                                        color: color,
                                        bold: true,
                                        tracking: 0.8
                                    )
                                    Text(level.rangeLabel)
                                        .font(Theme.Typography.caption)
                                        .foregroundStyle(theme.textSecondary)
                                        .monospacedDigit()
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, Theme.Spacing.sm)
                                .background(theme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(theme.border, lineWidth: 0.75)
                                )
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
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(theme.textPrimary)
                            .frame(width: 30, height: 30)
                            .background(theme.modalCloseBackground, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Fechar escala de estresse")
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}
