import SwiftUI

// MARK: - Sprites de Stress via ThemeAssetResolver (Regra: .interpolation(.none) apenas quando usesPixelInterpolation == true)

/// Renderiza o personagem de Stress do tema ativo (`stress_char_*` ou `pw_stress_char_*`).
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

/// Renderiza a mini-carinha de Stress do tema ativo (`stress_face_*` ou `pw_stress_face_*`).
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

// MARK: - Palco Hero Centralizado com Bonequinho Dinâmico + Glow Ambiente (Sem Caixa Pesada)

struct StressHeroStageView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let classification: StressZoneClassification?
    let latestDate: Date?
    let onOpenGuide: () -> Void

    @State private var isFloatingUp: Bool = false
    @State private var isAuraExpanded: Bool = false

    /// Os personagens ilustrados têm mais detalhe e ocupam mais espaço que os sprites.
    private var characterSize: CGFloat { theme.mode.isIllustrated ? 148 : 128 }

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
                                    .init(color: accentColor.opacity(theme.stressAuraOpacity), location: 0.0),
                                    .init(color: accentColor.opacity(theme.stressAuraOpacity * 0.40), location: 0.52),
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
                                    .init(color: accentColor.opacity(theme.stressAuraOpacity * 1.2), location: 0.0),
                                    .init(color: accentColor.opacity(theme.stressAuraOpacity * 0.48), location: 0.58),
                                    .init(color: accentColor.opacity(0.0), location: 1.0)
                                ],
                                center: .center,
                                startRadius: 6,
                                endRadius: 76
                            )
                        )
                        .frame(width: 152, height: 152)

                    // Sombra de contato elíptica sob os pés (ancora o personagem ao chão do cenário)
                    Ellipse()
                        .fill(theme.stressStageContactShadow)
                        .frame(width: 76, height: 12)
                        .blur(radius: 7)
                        .scaleEffect(isFloatingUp ? 0.9 : 1.0)
                        .offset(y: classification == nil ? 54 : 60)

                    Group {
                        if let classification {
                            StressPixelCharacterView(mood: classification.mood, size: characterSize)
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
                            StressPixelCharacterView(mood: .normal, size: characterSize * 0.9)
                                .opacity(0.45)
                        }
                    }
                    .offset(y: isFloatingUp ? -3 : 3)
                }
                .frame(height: characterSize + 36)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .animation(
                reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.78),
                value: classification?.mood
            )

            VStack(spacing: Theme.Spacing.xs) {
                if let classification {
                    VStack(spacing: 5) {
                        SignatureBadge(topic: .stress, accent: accentColor)
                        ZoneLabel(
                            text: theme.assetResolver.stressZoneSubtitle(for: classification.mood),
                            size: 20,
                            color: theme.isArtDeco ? ArtDecoPaletteTokens.goldHighlight : accentColor
                        )
                        .id("label_\(classification.mood.rawValue)")
                        .transition(.opacity)
                    }

                    scorePill(score: classification.score, date: latestDate, color: accentColor)

                    Text(classification.mood.guidanceMessage)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary.opacity(0.9))
                        .multilineTextAlignment(.center)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 312)
                        .padding(.top, 2)
                } else {
                    ZoneLabel(text: "SEM LEITURA", size: 16, color: theme.textSecondary)
                    Text("Use o Apple Watch ao longo do dia para acompanhar seu ritmo autonômico.")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 300)
                }
            }
        }
        .padding(.horizontal, Theme.Spacing.md)
        .padding(.top, 18)
        .padding(.bottom, 26)
        .frame(maxWidth: .infinity)
        .background { stageBackdrop }
        .onAppear {
            startAmbientAnimations()
        }
        .onDisappear {
            isFloatingUp = false
            isAuraExpanded = false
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
        let timeStr = date.map(DateFormat.time.string)

        return HStack(spacing: Theme.Spacing.xs) {
            RoundedRectangle(cornerRadius: theme.isEightBit ? 0 : 3.5)
                .fill(color)
                .frame(width: 7, height: 7)

            Text("\(score)")
                .vitalFont(.compactMetricValue)
                .foregroundStyle(theme.textPrimary)
                .monospacedDigit()
                .contentTransition(reduceMotion ? .identity : .numericText())

            if let timeStr {
                Text("•")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary.opacity(0.65))

                Text(timeStr)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textSecondary)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background {
            if theme.isEightBit {
                PixelHardShadowBoxBackground(
                    surface: theme.surfaceElevated,
                    shadowColor: theme.pixelOuterBorder.opacity(0.95),
                    offsetX: 2,
                    offsetY: 2
                )
            } else {
                theme.pillShape
                    .fill(theme.surfaceElevated.opacity(0.92))
                    .shadow(color: theme.cardShadow.color, radius: 8, x: 0, y: 3)
            }
        }
        .overlay {
            theme.pillShape.strokeBorder(
                theme.mode.isIllustrated ? theme.controlBorder : color.opacity(theme.isEightBit ? 1 : 0.38),
                lineWidth: theme.isEightBit ? 1.5 : 1
            )
        }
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

    // MARK: - Cenário Dinâmico por Zona (fusão invisível no fundo da tela)

    /// Proporção dos cenários `stress_bg_*` (1200x675).
    private static let backdropAspect: CGFloat = 1200.0 / 675.0

    /// Ponto focal horizontal de cada cena (fração da largura da imagem).
    private func backdropFocusX(for mood: StressMoodLevel) -> CGFloat {
        switch mood {
        case .great: return 0.54        // entre a varanda/mar e a pérgola
        case .normal: return 0.50       // centro do escritório
        case .payAttention: return 0.50 // portão central industrial
        case .overload: return 0.50     // núcleo do reator
        }
    }

    private var stageBackdrop: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                backdropScene(for: activeMood, size: size)
                    .id(activeMood)
                    .transition(.opacity)
            }
            .frame(width: size.width, height: size.height)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: activeMood)
            .mask {
                // Fade orgânico topo/base: o cenário nasce sob o seletor e derrete antes do trio de métricas.
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black.opacity(0.55), location: 0.07),
                        .init(color: .black, location: 0.18),
                        .init(color: .black, location: 0.70),
                        .init(color: .black.opacity(0.5), location: 0.87),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func backdropScene(for mood: StressMoodLevel, size: CGSize) -> some View {
        let aspect = Self.backdropAspect
        let scaledHeight = max(size.height, size.width / aspect)
        let scaledWidth = scaledHeight * aspect
        let overflowX = max(0, (scaledWidth - size.width) / 2)
        let rawOffset = (0.5 - backdropFocusX(for: mood)) * scaledWidth
        let offsetX = min(max(rawOffset, -overflowX), overflowX)
        let scrim = theme.stressStageScrim(for: mood)
        let tint = theme.moodColor(for: mood)
        let resolver = theme.assetResolver
        // Centro do personagem em fração da altura do palco.
        let characterCenter = UnitPoint(x: 0.5, y: 0.34)

        return ZStack {
            Image(resolver.stressBackgroundAsset(for: mood))
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: scaledWidth, height: scaledHeight)
                .blur(radius: resolver.stressBackgroundBlurRadius, opaque: true)
                .saturation(theme.mode.isIllustrated ? 0.88 : 0.76)
                .offset(x: offsetX)
                .frame(width: size.width, height: size.height)
                .clipped()

            // Escurecimento (escuro) / véu claro (Claro), calibrado por cena.
            scrim.color.opacity(scrim.opacity)

            // Tint sutil na cor da zona.
            tint.opacity(theme.stressStageTintOpacity(for: mood))

            // Spotlight central atrás do personagem.
            RadialGradient(
                colors: [theme.stressStageSpotlight, theme.stressStageSpotlight.opacity(0)],
                center: characterCenter,
                startRadius: 0,
                endRadius: max(size.width, size.height) * 0.42
            )

            // Vinheta lateral + cantos guiando o olhar ao centro.
            LinearGradient(
                stops: [
                    .init(color: theme.stressStageEdgeVeil, location: 0),
                    .init(color: theme.stressStageEdgeVeil.opacity(0), location: 0.26),
                    .init(color: theme.stressStageEdgeVeil.opacity(0), location: 0.74),
                    .init(color: theme.stressStageEdgeVeil, location: 1)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            RadialGradient(
                colors: [.clear, theme.stressStageEdgeVeil.opacity(0.6)],
                center: characterCenter,
                startRadius: size.width * 0.38,
                endRadius: max(size.width, size.height) * 0.85
            )

            // Reforço na base sob rótulo / pílula / frase.
            LinearGradient(
                stops: [
                    .init(color: theme.stressStageBaseVeil.opacity(0), location: 0.42),
                    .init(color: theme.stressStageBaseVeil, location: 0.68),
                    .init(color: theme.stressStageBaseVeil, location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .frame(width: size.width, height: size.height)
    }

    private var accessibilitySummary: String {
        guard let classification else { return "Sem leitura recente" }
        let timeStr = latestDate.map { "às \(DateFormat.time.string(from: $0))" } ?? ""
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
                                        ZoneLabel(
                                            text: theme.assetResolver.stressZoneShortTitle(for: mood),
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
                                        text: theme.assetResolver.stressMatrixSubtitle(for: level),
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
