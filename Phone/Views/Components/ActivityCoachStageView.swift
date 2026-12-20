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

    private let coachHeight: CGFloat = 215
    private let tailFraction: Double = 0.30
    /// Centro da cabeça do Coach em fração da largura do sprite.
    private let coachHeadFraction: CGFloat = 0.45

    private var effectiveCoachHeight: CGFloat {
        if theme.isEightBit { return 192 }
        if theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf { return 212 }
        return coachHeight
    }

    var body: some View {
        VStack(alignment: .coachTail, spacing: 0) {
            bubble
                .padding(.horizontal, 18)
                .alignmentGuide(.coachTail) { d in
                    if theme.isPitWall {
                        return 18 + PitWallTeamRadioBubbleView<EmptyView>.tailTipOffset(width: d.width - 36, tailFraction: tailFraction)
                    }
                    if theme.isSolarpunk {
                        return 18 + SolarpunkGreenhouseBubbleView<EmptyView>.tailTipOffset(width: d.width - 36, tailFraction: tailFraction)
                    }
                    if theme.isArtDeco {
                        return 18 + ArtDecoAthleticClubBubbleView<EmptyView>.tailTipOffset(width: d.width - 36, tailFraction: tailFraction)
                    }
                    if theme.isCaliforniaSurf {
                        return 18 + CaliforniaSurfShackBubbleView<EmptyView>.tailTipOffset(width: d.width - 36, tailFraction: tailFraction)
                    }
                    if theme.isEightBit {
                        return 18 + PixelSpeechBubbleView<EmptyView>.tailTipOffset(width: d.width - 36, tailFraction: tailFraction)
                    }
                    return 18 + ModernCoachBubbleView<EmptyView>.tailTipOffset(width: d.width - 36, tailFraction: tailFraction)
                }

            coach
                .padding(.top, 2)
                .alignmentGuide(.coachTail) { d in
                    // Coach moderno dos temas padrão fica centralizado no canvas 512×640: cabeça em ~54%.
                    d.width * (theme.assetResolver.usesDefaultModernAssets ? 0.54 : coachHeadFraction)
                }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, theme.isEightBit ? 14 : ((theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf) ? 18 : 30))
        .padding(.bottom, theme.isEightBit ? 10 : ((theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf) ? 18 : 34))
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

    private var bubble: some View {
        Group {
            if theme.isPitWall {
                PitWallTeamRadioBubbleView(tailFraction: tailFraction) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .center, spacing: 6) {
                            ThemedIcon(sfSymbol: "sparkles", pixelAsset: .iconAI, size: 15)

                            Text(isGenerating ? "TEAM RADIO // ANALISANDO..." : "TEAM RADIO // RACE ENGINEER")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .tracking(1.0)
                                .foregroundStyle(theme.accent)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .opacity(isGenerating && pulse ? 0.45 : 1)

                            Spacer(minLength: 4)

                            Button(action: onRefresh) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundStyle(theme.accent)
                                    .rotationEffect(.degrees(isGenerating && pulse && !reduceMotion ? 180 : 0))
                                    .frame(width: 26, height: 22)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(isGenerating)
                            .accessibilityLabel("Atualizar resumo da semana")
                        }

                        Rectangle()
                            .fill(theme.accent.opacity(0.35))
                            .frame(height: 0.75)

                        Text(text)
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(theme.textPrimary.opacity(isPlaceholder && pulse ? 0.45 : 0.94))
                            .lineSpacing(2.5)
                            .multilineTextAlignment(.leading)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 5)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentTransition(.opacity)
                            .animation(.easeInOut(duration: 0.3), value: text)
                    }
                }
            } else if theme.isSolarpunk {
                SolarpunkGreenhouseBubbleView(tailFraction: tailFraction) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .center, spacing: 6) {
                            ThemedIcon(sfSymbol: "sparkles", pixelAsset: .iconAI, size: 16)

                            Text(isGenerating ? "BIO-COACH • ANALISANDO..." : "BIO-COACH • RESUMO DA SEMANA")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .tracking(0.85)
                                .foregroundStyle(SolarpunkPaletteTokens.antiqueBrassInk)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .opacity(isGenerating && pulse ? 0.45 : 1)

                            Spacer(minLength: 4)

                            Button(action: onRefresh) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundStyle(SolarpunkPaletteTokens.antiqueBrassInk)
                                    .rotationEffect(.degrees(isGenerating && pulse && !reduceMotion ? 180 : 0))
                                    .frame(width: 26, height: 22)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(isGenerating)
                            .accessibilityLabel("Atualizar resumo da semana")
                        }

                        Rectangle()
                            .fill(SolarpunkPaletteTokens.brass.opacity(0.40))
                            .frame(height: 0.75)

                        Text(text)
                            .font(.system(.subheadline, design: .rounded).weight(.medium))
                            .foregroundStyle(SolarpunkPaletteTokens.botanicalInk.opacity(isPlaceholder && pulse ? 0.45 : 0.96))
                            .lineSpacing(2.2)
                            .multilineTextAlignment(.leading)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 5)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentTransition(.opacity)
                            .animation(.easeInOut(duration: 0.3), value: text)
                    }
                }
            } else if theme.isArtDeco {
                ArtDecoAthleticClubBubbleView(tailFraction: tailFraction) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .center, spacing: 6) {
                            ThemedIcon(sfSymbol: "sparkles", pixelAsset: .iconAI, size: 16)

                            Text(isGenerating ? "CLUBE ATLÉTICO • ANALISANDO..." : "CLUBE ATLÉTICO • RESUMO SEMANAL")
                                .font(.system(size: 9.8, weight: .bold, design: .serif))
                                .tracking(1.2)
                                .foregroundStyle(ArtDecoPaletteTokens.antiqueGoldInk)
                                .lineLimit(1)
                                .minimumScaleFactor(0.72)
                                .opacity(isGenerating && pulse ? 0.45 : 1)

                            Spacer(minLength: 4)

                            Button(action: onRefresh) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundStyle(ArtDecoPaletteTokens.antiqueGoldInk)
                                    .rotationEffect(.degrees(isGenerating && pulse && !reduceMotion ? 180 : 0))
                                    .frame(width: 26, height: 22)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(isGenerating)
                            .accessibilityLabel("Atualizar resumo da semana")
                        }

                        Rectangle()
                            .fill(ArtDecoPaletteTokens.champagneGold.opacity(0.55))
                            .frame(height: 0.85)

                        Text(text)
                            .font(.system(.subheadline, design: .default).weight(.medium))
                            .foregroundStyle(ArtDecoPaletteTokens.obsidianInk.opacity(isPlaceholder && pulse ? 0.45 : 0.96))
                            .lineSpacing(2.2)
                            .multilineTextAlignment(.leading)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 5)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentTransition(.opacity)
                            .animation(.easeInOut(duration: 0.3), value: text)
                    }
                }
            } else if theme.isCaliforniaSurf {
                CaliforniaSurfShackBubbleView(tailFraction: tailFraction) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .center, spacing: 6) {
                            ThemedIcon(sfSymbol: "sparkles", pixelAsset: .iconAI, size: 16)

                            Text(isGenerating ? "SURF COACH • LENDO O MAR..." : "SURF COACH • RESUMO SEMANAL")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .tracking(0.9)
                                .foregroundStyle(CaliforniaSurfPaletteTokens.woodInk)
                                .lineLimit(1)
                                .minimumScaleFactor(0.72)
                                .opacity(isGenerating && pulse ? 0.45 : 1)

                            Spacer(minLength: 4)

                            Button(action: onRefresh) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundStyle(CaliforniaSurfPaletteTokens.woodInk)
                                    .rotationEffect(.degrees(isGenerating && pulse && !reduceMotion ? 180 : 0))
                                    .frame(width: 26, height: 22)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(isGenerating)
                            .accessibilityLabel("Atualizar resumo da semana")
                        }

                        Rectangle()
                            .fill(CaliforniaSurfPaletteTokens.woodInk.opacity(0.25))
                            .frame(height: 0.85)

                        Text(text)
                            .font(.system(.subheadline, design: .rounded).weight(.medium))
                            .foregroundStyle(CaliforniaSurfPaletteTokens.woodInk.opacity(isPlaceholder && pulse ? 0.45 : 0.96))
                            .lineSpacing(2.2)
                            .multilineTextAlignment(.leading)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 5)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentTransition(.opacity)
                            .animation(.easeInOut(duration: 0.3), value: text)
                    }
                }
            } else if !theme.isEightBit {
                ModernCoachBubbleView(tailFraction: tailFraction) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .center, spacing: 6) {
                            ThemedIcon(sfSymbol: "sparkles", pixelAsset: .iconAI, size: 14)

                            Text(isGenerating ? "Analisando..." : "Coach IA • Resumo da semana")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(theme.textSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .opacity(isGenerating && pulse ? 0.45 : 1)

                            Spacer(minLength: 4)

                            Button(action: onRefresh) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(theme.accent)
                                    .rotationEffect(.degrees(isGenerating && pulse && !reduceMotion ? 180 : 0))
                                    .frame(width: 28, height: 22)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(isGenerating)
                            .accessibilityLabel("Atualizar resumo da semana")
                        }

                        Text(text)
                            .font(.system(.subheadline, design: .default).weight(.medium))
                            .foregroundStyle(theme.textPrimary.opacity(isPlaceholder && pulse ? 0.45 : 0.96))
                            .lineSpacing(2.5)
                            .multilineTextAlignment(.leading)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 5)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentTransition(.opacity)
                            .animation(.easeInOut(duration: 0.3), value: text)
                    }
                }
            } else {
                PixelSpeechBubbleView(tailFraction: tailFraction) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .center, spacing: 6) {
                            PixelLabel(
                                text: isGenerating ? "Analisando..." : "Coach IA • Resumo da semana",
                                size: 9,
                                color: theme.coachBubbleSecondaryText,
                                tracking: 0.8,
                                alignment: .leading,
                                relativeTo: .caption2
                            )
                            .opacity(isGenerating && pulse ? 0.45 : 1)

                            Spacer(minLength: 4)

                            Button(action: onRefresh) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(theme.coachBubbleNavy)
                                    .rotationEffect(.degrees(isGenerating && pulse && !reduceMotion ? 180 : 0))
                                    .frame(width: 28, height: 22)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(isGenerating)
                            .accessibilityLabel("Atualizar resumo da semana")
                        }

                        Text(text)
                            .font(.system(.subheadline, design: .rounded).weight(.medium))
                            .foregroundStyle(theme.coachBubbleText.opacity(isPlaceholder && pulse ? 0.45 : 1))
                            .lineSpacing(2)
                            .multilineTextAlignment(.leading)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 5)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentTransition(.opacity)
                            .animation(.easeInOut(duration: 0.3), value: text)
                    }
                }
            }
        }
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
        .accessibilityAction(named: "Atualizar resumo", onRefresh)
    }

    // MARK: - Coach

    private var coach: some View {
        let h = effectiveCoachHeight
        let resolver = theme.assetResolver
        return ThemedSpriteImage(
            name: resolver.activityCoachAsset,
            usesPixelInterpolation: resolver.usesPixelInterpolation
        )
        .frame(height: h)
        .shadow(color: theme.coachRimGlow, radius: (theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf) ? 7 : 5, x: 0, y: 0)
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
                    .saturation((theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf) ? 0.88 : 0.8)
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
