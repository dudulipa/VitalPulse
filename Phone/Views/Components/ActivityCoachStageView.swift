import SwiftUI

private extension HorizontalAlignment {
    /// Alinha a ponta da cauda do balão com a cabeça do Coach.
    enum CoachTail: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[HorizontalAlignment.center] }
    }

    static let coachTail = HorizontalAlignment(CoachTail.self)
}

/// Palco da aba Activity: academia desfocada e fundida ao fundo da tela, balão com o resumo semanal da IA
/// (moderno nos temas padrão, pixelado no 8-Bit, temático nos ilustrados) e o Coach em primeiro plano.
struct ActivityCoachStageView: View {
    let text: String
    let isPlaceholder: Bool
    let isGenerating: Bool
    let onRefresh: () -> Void
    let onOpenChat: () -> Void

    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var appeared = false
    @State private var pulse = false

    static let coachAssetName = "activity_coach_avatar"
    static let gymAssetName = "activity_gym_bg"

    private let tailFraction: Double = 0.30
    private let bubbleInset: CGFloat = 18
    /// Centro da cabeça do Coach em fração da largura do sprite.
    private let coachHeadFraction: CGFloat = 0.45

    private var coachHeight: CGFloat {
        if theme.isEightBit { return 192 }
        return theme.mode.isIllustrated ? 212 : 215
    }

    private var stagePadding: (top: CGFloat, bottom: CGFloat) {
        if theme.isEightBit { return (14, 10) }
        return theme.mode.isIllustrated ? (18, 18) : (30, 34)
    }

    var body: some View {
        VStack(alignment: .coachTail, spacing: 0) {
            bubble
                .padding(.horizontal, bubbleInset)
                .alignmentGuide(.coachTail) { d in
                    bubbleInset + tailTipOffset(width: d.width - 2 * bubbleInset)
                }

            coach
                .padding(.top, 2)
                .alignmentGuide(.coachTail) { d in
                    // Coach moderno dos temas padrão fica centralizado no canvas 512×640: cabeça em ~54%.
                    d.width * (theme.assetResolver.usesDefaultModernAssets ? 0.54 : coachHeadFraction)
                }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, stagePadding.top)
        .padding(.bottom, stagePadding.bottom)
        .background { backdrop }
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 6)
        .onAppear {
            guard !appeared else { return }
            if reduceMotion {
                appeared = true
            } else {
                withAnimation(.easeOut(duration: 0.45)) { appeared = true }
            }
        }
    }

    // MARK: - Balão

    private struct BubbleStyle {
        let title: String
        let busyTitle: String
        var titleFont: Font = .system(size: 10, weight: .bold, design: .rounded)
        var titleTracking: CGFloat = 0
        let titleColor: Color
        let refreshColor: Color
        /// Filete sob o título, nos balões emoldurados.
        var rule: Color? = nil
        var textFont: Font = .system(.subheadline, design: .rounded).weight(.medium)
        let textColor: Color
    }

    private var bubbleStyle: BubbleStyle {
        switch theme.mode {
        case .light, .darkGray, .megaDark:
            return BubbleStyle(
                title: "Coach IA • Resumo da semana",
                busyTitle: "Analisando...",
                titleFont: .system(size: 12, weight: .semibold, design: .rounded),
                titleColor: theme.textSecondary,
                refreshColor: theme.accent,
                textFont: .system(.subheadline, design: .default).weight(.medium),
                textColor: theme.textPrimary
            )
        case .eightBit:
            return BubbleStyle(
                title: "Coach IA • Resumo da semana",
                busyTitle: "Analisando...",
                titleFont: PixelFont.font(size: 9, bold: false, relativeTo: .caption2),
                titleTracking: 0.8,
                titleColor: theme.coachBubbleSecondaryText,
                refreshColor: theme.coachBubbleNavy,
                textColor: theme.coachBubbleText
            )
        case .pitWall:
            return BubbleStyle(
                title: "TEAM RADIO // RACE ENGINEER",
                busyTitle: "TEAM RADIO // ANALISANDO...",
                titleFont: .system(size: 10, weight: .bold, design: .monospaced),
                titleTracking: 1.0,
                titleColor: theme.accent,
                refreshColor: theme.accent,
                rule: theme.accent.opacity(0.35),
                textFont: Theme.Typography.subheadline,
                textColor: theme.textPrimary
            )
        case .solarpunk:
            return BubbleStyle(
                title: "BIO-COACH • RESUMO DA SEMANA",
                busyTitle: "BIO-COACH • ANALISANDO...",
                titleTracking: 0.85,
                titleColor: SolarpunkPaletteTokens.antiqueBrassInk,
                refreshColor: SolarpunkPaletteTokens.antiqueBrassInk,
                rule: SolarpunkPaletteTokens.brass.opacity(0.40),
                textColor: SolarpunkPaletteTokens.botanicalInk
            )
        case .artDeco:
            return BubbleStyle(
                title: "CLUBE ATLÉTICO • RESUMO SEMANAL",
                busyTitle: "CLUBE ATLÉTICO • ANALISANDO...",
                titleFont: .system(size: 9.8, weight: .bold, design: .serif),
                titleTracking: 1.2,
                titleColor: ArtDecoPaletteTokens.antiqueGoldInk,
                refreshColor: ArtDecoPaletteTokens.antiqueGoldInk,
                rule: ArtDecoPaletteTokens.champagneGold.opacity(0.55),
                textFont: .system(.subheadline, design: .default).weight(.medium),
                textColor: ArtDecoPaletteTokens.obsidianInk
            )
        case .californiaSurf:
            return BubbleStyle(
                title: "SURF COACH • RESUMO SEMANAL",
                busyTitle: "SURF COACH • LENDO O MAR...",
                titleTracking: 0.9,
                titleColor: CaliforniaSurfPaletteTokens.woodInk,
                refreshColor: CaliforniaSurfPaletteTokens.woodInk,
                rule: CaliforniaSurfPaletteTokens.woodInk.opacity(0.25),
                textColor: CaliforniaSurfPaletteTokens.woodInk
            )
        }
    }

    private func tailTipOffset(width: CGFloat) -> CGFloat {
        switch theme.mode {
        case .light, .darkGray, .megaDark:
            return ModernCoachBubbleView<EmptyView>.tailTipOffset(width: width, tailFraction: tailFraction)
        case .eightBit:
            return PixelSpeechBubbleView<EmptyView>.tailTipOffset(width: width, tailFraction: tailFraction)
        case .pitWall:
            return PitWallTeamRadioBubbleView<EmptyView>.tailTipOffset(width: width, tailFraction: tailFraction)
        case .solarpunk:
            return SolarpunkGreenhouseBubbleView<EmptyView>.tailTipOffset(width: width, tailFraction: tailFraction)
        case .artDeco:
            return ArtDecoAthleticClubBubbleView<EmptyView>.tailTipOffset(width: width, tailFraction: tailFraction)
        case .californiaSurf:
            return CaliforniaSurfShackBubbleView<EmptyView>.tailTipOffset(width: width, tailFraction: tailFraction)
        }
    }

    @ViewBuilder
    private var framedBubble: some View {
        switch theme.mode {
        case .light, .darkGray, .megaDark:
            ModernCoachBubbleView(tailFraction: tailFraction) { bubbleContent }
        case .eightBit:
            PixelSpeechBubbleView(tailFraction: tailFraction) { bubbleContent }
        case .pitWall:
            PitWallTeamRadioBubbleView(tailFraction: tailFraction) { bubbleContent }
        case .solarpunk:
            SolarpunkGreenhouseBubbleView(tailFraction: tailFraction) { bubbleContent }
        case .artDeco:
            ArtDecoAthleticClubBubbleView(tailFraction: tailFraction) { bubbleContent }
        case .californiaSurf:
            CaliforniaSurfShackBubbleView(tailFraction: tailFraction) { bubbleContent }
        }
    }

    private var bubbleContent: some View {
        let style = bubbleStyle
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 6) {
                if !theme.isEightBit {
                    ThemedIcon(sfSymbol: "sparkles", pixelAsset: .iconAI, size: 15)
                }

                Text(isGenerating ? style.busyTitle : style.title)
                    .font(style.titleFont)
                    .tracking(style.titleTracking)
                    .foregroundStyle(style.titleColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .opacity(isGenerating && pulse ? 0.45 : 1)

                Spacer(minLength: 4)

                Button(action: onRefresh) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(style.refreshColor)
                        .rotationEffect(.degrees(isGenerating && pulse ? 180 : 0))
                        .frame(width: 28, height: 22)
                        // A área de toque chega a 44 pt sem aumentar a altura do balão.
                        .contentShape(Rectangle().inset(by: -11))
                }
                .buttonStyle(.plain)
                .disabled(isGenerating)
            }

            if let rule = style.rule {
                Rectangle()
                    .fill(rule)
                    .frame(height: 0.75)
            }

            Text(text)
                .font(style.textFont)
                .foregroundStyle(style.textColor.opacity(isPlaceholder && pulse ? 0.45 : 0.96))
                .lineSpacing(2.2)
                .multilineTextAlignment(.leading)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 5)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentTransition(.opacity)
                .animation(.easeInOut(duration: 0.3), value: text)
        }
    }

    private var bubble: some View {
        framedBubble
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpenChat)
        .onChange(of: isGenerating || isPlaceholder, initial: true) { _, active in
            guard !reduceMotion else { pulse = false; return }
            if active {
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { pulse = true }
            } else {
                withAnimation(.easeOut(duration: 0.2)) { pulse = false }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Coach IA, resumo da semana")
        .accessibilityValue(text)
        .accessibilityHint("Toque para continuar a conversa com a IA")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, onOpenChat)
        .accessibilityAction(named: "Atualizar resumo") {
            if !isGenerating { onRefresh() }
        }
    }

    // MARK: - Coach

    private var coach: some View {
        let h = coachHeight
        let resolver = theme.assetResolver
        return ThemedSpriteImage(
            name: resolver.activityCoachAsset,
            usesPixelInterpolation: resolver.usesPixelInterpolation
        )
        .frame(height: h)
        .shadow(color: theme.coachRimGlow, radius: theme.mode.isIllustrated ? 7 : 5, x: 0, y: 0)
        .background(alignment: .center) {
            // Rim glow suave atrás da silhueta (ciano elétrico no Pit Wall F1).
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [theme.coachRimGlow.opacity(0.55), theme.coachRimGlow.opacity(0)],
                        center: .center,
                        startRadius: 4,
                        endRadius: h * 0.52
                    )
                )
                .frame(width: h * 0.95, height: h * 1.05)
                .blur(radius: 10)
        }
        .background(alignment: .bottom) {
            // Sombra de contato elíptica sob os tênis.
            Ellipse()
                .fill(theme.coachContactShadow)
                .frame(width: h * 0.46, height: 12)
                .blur(radius: 8)
                .offset(y: 4)
        }
        .accessibilityHidden(true)
    }

    // MARK: - Cenário (fusão invisível no fundo da tela)

    private var backdrop: some View {
        let resolver = theme.assetResolver
        return GeometryReader { geo in
            let size = geo.size
            let coachCenter = UnitPoint(x: tailFraction + 0.04, y: 0.70)
            ZStack {
                Image(resolver.activityBackgroundAsset)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width + 40, height: size.height + 40)
                    .blur(radius: resolver.activityBackgroundBlurRadius, opaque: true)
                    .saturation(theme.mode.isIllustrated ? 0.88 : 0.8)
                    .frame(width: size.width, height: size.height)
                    .clipped()

                theme.coachStageDimColor.opacity(theme.coachStageDimOpacity)

                // Spotlight radial atrás do Coach.
                RadialGradient(
                    colors: [theme.coachStageSpotlight, theme.coachStageSpotlight.opacity(0)],
                    center: coachCenter,
                    startRadius: 0,
                    endRadius: max(size.width, size.height) * 0.45
                )

                // Vinheta direcional nas laterais.
                LinearGradient(
                    stops: [
                        .init(color: theme.coachStageEdgeVeil, location: 0),
                        .init(color: theme.coachStageEdgeVeil.opacity(0), location: 0.28),
                        .init(color: theme.coachStageEdgeVeil.opacity(0), location: 0.72),
                        .init(color: theme.coachStageEdgeVeil, location: 1)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
            .frame(width: size.width, height: size.height)
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black.opacity(0.55), location: 0.08),
                        .init(color: .black, location: 0.2),
                        .init(color: .black, location: 0.74),
                        .init(color: .black.opacity(0.5), location: 0.9),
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
}

/// Balão moderno do Coach nos temas padrão (Claro / Escuro / Mega Escuro): vidro translúcido estilo iOS 26,
/// cantos de 20pt e ponta suave apontando para o Coach. O balão pixelado fica exclusivo do tema `8-Bit`.
struct ModernCoachBubbleView<Content: View>: View {
    @Environment(\.vitalTheme) private var theme
    var tailFraction: Double = 0.30
    @ViewBuilder var content: () -> Content

    private static var cornerRadius: CGFloat { 20 }
    private static var tailWidth: CGFloat { 20 }

    static func tailTipOffset(width: CGFloat, tailFraction: Double = 0.30) -> CGFloat {
        let center = min(max(width * CGFloat(tailFraction), cornerRadius + tailWidth), width - cornerRadius - tailWidth)
        return center - tailWidth * 0.14
    }

    var body: some View {
        // Mesma geometria de balão arredondado com ponta orgânica do Solarpunk, sem a moldura temática.
        let shape = SolarpunkGreenhouseBubbleShape(cornerRadius: Self.cornerRadius, tailFraction: tailFraction, tailWidth: Self.tailWidth)
        let isLight = theme.mode == .light

        content()
            .padding(.horizontal, 16)
            .padding(.top, 13)
            .padding(.bottom, 25)
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    // Véu de contraste sobre o vidro: texto legível sobre a academia em qualquer tema.
                    shape.fill(isLight ? Color.white.opacity(0.78) : theme.surfaceElevated.opacity(0.80))
                    shape.stroke(isLight ? Color.black.opacity(0.07) : Color.white.opacity(0.14), lineWidth: 0.75)
                }
                .shadow(color: .black.opacity(isLight ? 0.14 : 0.42), radius: 14, x: 0, y: 6)
                .allowsHitTesting(false)
            }
    }
}
