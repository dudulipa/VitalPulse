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

                    // Sombra de contato elíptica sob os pés (ancora o personagem ao chão do cenário)
                    Ellipse()
                        .fill(theme.stressStageContactShadow)
                        .frame(width: 76, height: 12)
                        .blur(radius: 7)
                        .scaleEffect(isFloatingUp ? 0.9 : 1.0)
                        .offset(y: classification == nil ? 54 : 60)

                    // Sprite centralizado (128x128pt no legado/8-Bit, 148x148pt nos temas ilustrados Pit Wall / Solarpunk / Art Déco)
                    Group {
                        if let classification {
                            StressPixelCharacterView(
                                mood: classification.mood,
                                size: (theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf) ? 148 : 128
                            )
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
                            StressPixelCharacterView(mood: .normal, size: (theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf) ? 132 : 116)
                                .opacity(0.45)
                        }
                    }
                    .offset(y: isFloatingUp ? -3 : 3)
                    .shadow(
                        color: accentColor.opacity(theme.mode == .light ? 0.22 : ((theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf) ? 0.34 : 0.42)),
                        radius: theme.mode == .light ? 12 : 18,
                        x: 0,
                        y: 6
                    )
                }
                .frame(height: (theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf) ? 182 : 168)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .animation(
                reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.78),
                value: classification?.mood
            )

            // 2. Rótulo de Zona (8-Bits nos temas base/RPG; badge técnico Pit Wall F1 em .pitWall)
            VStack(spacing: Theme.Spacing.xs) {
                if let classification {
                    let zoneLabel = theme.assetResolver.stressZoneSubtitle(for: classification.mood)
                    if theme.isPitWall {
                        VStack(spacing: 5) {
                            PitWallTelemetryTag(text: "THM // STRESS", accent: accentColor)
                            Text(zoneLabel)
                                .font(.system(size: 22, weight: .bold, design: .monospaced))
                                .tracking(2.0)
                                .foregroundStyle(accentColor)
                                .id("label_\(classification.mood.rawValue)")
                                .transition(.opacity)
                        }
                    } else if theme.isSolarpunk {
                        VStack(spacing: 5) {
                            SolarpunkBioBadge(text: "ESTUFA • ESTRESSE", accent: accentColor)
                            Text(zoneLabel)
                                .font(.system(size: 19, weight: .bold, design: .rounded))
                                .tracking(1.1)
                                .foregroundStyle(accentColor)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .id("label_\(classification.mood.rawValue)")
                                .transition(.opacity)
                        }
                    } else if theme.isArtDeco {
                        VStack(spacing: 5) {
                            ArtDecoGildedBadge(text: "ART DÉCO • ESTRESSE", accent: theme.artDecoGold)
                            Text(zoneLabel)
                                .font(.system(size: 19, weight: .semibold, design: .serif))
                                .tracking(1.6)
                                .foregroundStyle(ArtDecoPaletteTokens.goldHighlight)
                                .lineLimit(1)
                                .minimumScaleFactor(0.72)
                                .id("label_\(classification.mood.rawValue)")
                                .transition(.opacity)
                        }
                    } else if theme.isCaliforniaSurf {
                        VStack(spacing: 5) {
                            CaliforniaSurfBadge(text: "SURF REPORT • ESTRESSE", accent: theme.californiaSurfMustard)
                            Text(zoneLabel)
                                .font(.system(size: 19, weight: .heavy, design: .rounded))
                                .tracking(1.0)
                                .foregroundStyle(accentColor)
                                .lineLimit(1)
                                .minimumScaleFactor(0.68)
                                .id("label_\(classification.mood.rawValue)")
                                .transition(.opacity)
                        }
                    } else {
                        PixelLabel(
                            text: zoneLabel,
                            size: 20,
                            color: accentColor,
                            bold: !theme.isEightBit,
                            tracking: 1.4,
                            glowRadius: theme.mode == .light ? 0 : (theme.isEightBit ? 0 : 10),
                            glowOpacity: theme.mode == .megaDark ? 0.55 : 0.42,
                            relativeTo: .title3
                        )
                        .shadow(color: theme.isEightBit ? .clear : theme.stressStageTextShadow, radius: 1.5, x: 0, y: 1)
                        .id("label_\(classification.mood.rawValue)")
                        .transition(.opacity)
                    }

                    // 3. Pílula Translúcida Refinada (`58 • 14:00`)
                    scorePill(score: classification.score, date: latestDate, color: accentColor)

                    // 4. Frase Curta de Orientação de Bem-Estar
                    Text(classification.mood.guidanceMessage)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary.opacity(0.86))
                        .multilineTextAlignment(.center)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 312)
                        .padding(.top, 2)
                        .shadow(color: (theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf) ? .clear : theme.stressStageTextShadow, radius: 2, x: 0, y: 1)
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
        .padding(.horizontal, Theme.Spacing.md)
        .padding(.top, 18)
        .padding(.bottom, 26)
        .frame(maxWidth: .infinity)
        .background { stageBackdrop }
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
        case .light: Color.white.opacity(0.86)
        case .darkGray: theme.surfaceElevated.opacity(0.88)
        case .megaDark: theme.surfaceElevated.opacity(0.92)
        case .eightBit: theme.surfaceElevated
        case .pitWall, .solarpunk, .artDeco, .californiaSurf: theme.surface.opacity(0.94)
        }

        return HStack(spacing: Theme.Spacing.xs) {
            RoundedRectangle(cornerRadius: theme.isEightBit ? 0 : 99, style: .continuous)
                .fill(color)
                .frame(width: 7, height: 7)
                .shadow(color: theme.isEightBit ? .clear : color.opacity(0.65), radius: 4, x: 0, y: 0)

            Text("\(score)")
                .vitalFont(.compactMetricValue)
                .foregroundStyle(theme.textPrimary)
                .monospacedDigit()
                .contentTransition(reduceMotion ? .identity : .numericText())

            if let timeStr, !timeStr.isEmpty {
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
                    surface: pillFill,
                    shadowColor: theme.pixelOuterBorder.opacity(0.95),
                    offsetX: 2,
                    offsetY: 2
                )
            } else if theme.isPitWall {
                ChamferedRectangle(cut: 6)
                    .fill(pillFill)
                    .shadow(color: color.opacity(0.20), radius: 8, x: 0, y: 3)
            } else {
                RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                    .fill(pillFill)
                    .shadow(
                        color: theme.mode == .light ? Color.black.opacity(0.05) : color.opacity(0.14),
                        radius: 8,
                        x: 0,
                        y: 3
                    )
            }
        }
        .overlay {
            if theme.isPitWall {
                ChamferedRectangle(cut: 6)
                    .strokeBorder(color.opacity(0.55), lineWidth: 1.0)
            } else if theme.isSolarpunk {
                RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                    .strokeBorder(theme.solarpunkBrass.opacity(0.68), lineWidth: 1.2)
            } else if theme.isArtDeco {
                ArtDecoSteppedRectangle(step: 5)
                    .strokeBorder(theme.artDecoGold.opacity(0.78), lineWidth: 1.0)
            } else if theme.isCaliforniaSurf {
                RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                    .strokeBorder(theme.californiaSurfOrange.opacity(0.65), lineWidth: 1.1)
            } else {
                RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                    .strokeBorder(
                        theme.isEightBit ? color : color.opacity(theme.mode == .light ? 0.34 : 0.38),
                        lineWidth: theme.isEightBit ? 1.5 : 0.85
                    )
            }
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
                .saturation((theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf) ? 0.88 : 0.76)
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
                    .init(color: theme.stressStageBaseVeil.opacity(0), location: 0.46),
                    .init(color: theme.stressStageBaseVeil, location: 0.80),
                    .init(color: theme.stressStageBaseVeil, location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .frame(width: size.width, height: size.height)
    }

    private var outerAuraCoreOpacity: Double {
        switch theme.mode {
        case .light: return 0.24
        case .darkGray: return 0.34
        case .megaDark: return 0.40
        case .eightBit: return 0.28
        case .pitWall: return 0.30
        case .solarpunk: return 0.32
        case .artDeco: return 0.30
        case .californiaSurf: return 0.30
        }
    }

    private var outerAuraMidOpacity: Double {
        switch theme.mode {
        case .light: return 0.09
        case .darkGray: return 0.14
        case .megaDark: return 0.17
        case .eightBit: return 0.10
        case .pitWall: return 0.12
        case .solarpunk: return 0.13
        case .artDeco: return 0.12
        case .californiaSurf: return 0.12
        }
    }

    private var innerCoreOpacity: Double {
        switch theme.mode {
        case .light: return 0.30
        case .darkGray: return 0.42
        case .megaDark: return 0.48
        case .eightBit: return 0.34
        case .pitWall: return 0.36
        case .solarpunk: return 0.38
        case .artDeco: return 0.36
        case .californiaSurf: return 0.36
        }
    }

    private var innerMidOpacity: Double {
        switch theme.mode {
        case .light: return 0.10
        case .darkGray: return 0.16
        case .megaDark: return 0.19
        case .eightBit: return 0.12
        case .pitWall: return 0.14
        case .solarpunk: return 0.15
        case .artDeco: return 0.14
        case .californiaSurf: return 0.14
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
