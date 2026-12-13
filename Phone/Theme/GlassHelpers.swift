import SwiftUI

/// Container nativo de Liquid Glass (iOS 26+) com fallback seguro para iOS 17–25.
/// Envolve controles flutuantes próximos (barra superior, controles sobre o mapa) para
/// morphing e refração unificada do material vítreo.
struct VitalGlassContainer<Content: View>: View {
    @Environment(\.vitalTheme) private var theme
    let spacing: CGFloat?
    @ViewBuilder let content: () -> Content

    init(spacing: CGFloat? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        if theme.isEightBit || theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf {
            content()
        } else {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                if let spacing {
                    GlassEffectContainer(spacing: spacing) {
                        content()
                    }
                } else {
                    GlassEffectContainer {
                        content()
                    }
                }
            } else {
                content()
            }
            #else
            content()
            #endif
        }
    }
}

/// Aplica Liquid Glass nativo (`.glassEffect(.regular.interactive(), in: shape)`) no iOS 26+
/// e fallback `.ultraThinMaterial` + borda especular no iOS 17–25.
/// Usar exclusivamente em controles flutuantes (topo, mapa e seletores em pílula).
private struct VitalLiquidGlassModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let shape: S
    let interactive: Bool

    func body(content: Content) -> some View {
        if theme.isEightBit {
            eightBitBlock(content)
        } else if theme.isPitWall {
            pitWallBlock(content)
        } else if theme.isSolarpunk {
            solarpunkBlock(content)
        } else if theme.isArtDeco {
            artDecoBlock(content)
        } else if theme.isCaliforniaSurf {
            californiaSurfBlock(content)
        } else {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                content
                    .glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
            } else {
                fallbackGlass(content)
            }
            #else
            fallbackGlass(content)
            #endif
        }
    }

    /// Bloco RPG sólido com borda dupla e sombra dura geométrica (exclusivamente atrás da caixa) no tema `.eightBit`.
    private func eightBitBlock(_ content: Content) -> some View {
        content
            .background {
                PixelHardShadowBoxBackground(
                    surface: theme.surfaceElevated,
                    shadowColor: theme.pixelOuterBorder.opacity(0.95)
                )
            }
            .overlay(
                Rectangle()
                    .inset(by: 2)
                    .strokeBorder(theme.pixelInnerHighlight, lineWidth: 1.5)
                    .allowsHitTesting(false)
            )
            .overlay(
                Rectangle()
                    .strokeBorder(theme.pixelOuterBorder, lineWidth: 2)
                    .allowsHitTesting(false)
            )
    }

    /// Controle chanfrado técnico do tema `.pitWall` (sombra estritamente na camada de fundo).
    private func pitWallBlock(_ content: Content) -> some View {
        content
            .background {
                ChamferedRectangle(cut: 7)
                    .fill(theme.surfaceElevated)
                    .shadow(color: Color.black.opacity(0.40), radius: 8, x: 0, y: 3)
                    .overlay(
                        ChamferedRectangle(cut: 7)
                            .strokeBorder(theme.accent.opacity(0.38), lineWidth: 1.0)
                    )
                    .allowsHitTesting(false)
            }
    }

    /// Controle botânico de vidro e latão do tema `.solarpunk` (sombra estritamente na camada de fundo).
    private func solarpunkBlock(_ content: Content) -> some View {
        content
            .background {
                shape
                    .fill(theme.surfaceElevated.opacity(0.94))
                    .shadow(color: theme.cardShadow.color, radius: 8, x: 0, y: 3)
                    .overlay(
                        shape
                            .strokeBorder(theme.solarpunkBrass.opacity(0.58), lineWidth: 1.2)
                    )
                    .allowsHitTesting(false)
            }
    }

    /// Controle escalonado dourado do tema `.artDeco` (sombra estritamente na camada de fundo).
    private func artDecoBlock(_ content: Content) -> some View {
        content
            .background {
                ArtDecoSteppedRectangle(step: 5)
                    .fill(theme.surfaceElevated.opacity(0.96))
                    .shadow(color: theme.cardShadow.color, radius: 8, x: 0, y: 3)
                    .overlay(
                        ArtDecoSteppedRectangle(step: 5)
                            .strokeBorder(theme.artDecoGold.opacity(0.68), lineWidth: 1.0)
                    )
                    .overlay(
                        ArtDecoSteppedRectangle(step: 3.5, insetAmount: 2.5)
                            .strokeBorder(theme.artDecoGold.opacity(0.26), lineWidth: 0.65)
                    )
                    .allowsHitTesting(false)
            }
    }

    /// Controle retrô surf do tema `.californiaSurf`: ameixa sólida + borda dupla laranja/turquesa (sombra só no fundo).
    private func californiaSurfBlock(_ content: Content) -> some View {
        content
            .background {
                shape
                    .fill(theme.surfaceElevated.opacity(0.96))
                    .shadow(color: theme.cardShadow.color, radius: 8, x: 0, y: 3)
                    .overlay(
                        shape
                            .strokeBorder(theme.californiaSurfOrange.opacity(0.55), lineWidth: 1.1)
                    )
                    .overlay(
                        shape
                            .inset(by: 2.5)
                            .strokeBorder(theme.californiaSurfTurquoise.opacity(0.24), lineWidth: 0.7)
                    )
                    .allowsHitTesting(false)
            }
    }

    private func fallbackGlass(_ content: Content) -> some View {
        let shadow = theme.cardShadow
        return content
            .background(.ultraThinMaterial, in: shape)
            .overlay(
                shape.fill(theme.glassFallbackTint)
                    .allowsHitTesting(false)
            )
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            theme.glassSpecularTop,
                            theme.glassSpecularBottom
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: VitalTheme.Layout.glassSpecularStrokeWidth
                )
                .allowsHitTesting(false)
            )
            .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
    }
}

/// Estilo de botão nativo Liquid Glass (`.buttonStyle(.glass)` / `.buttonStyle(.glassProminent)`) no iOS 26+,
/// com fallback elegante em cápsula para iOS 17–25.
private struct VitalGlassActionButtonModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let prominent: Bool

    func body(content: Content) -> some View {
        if theme.isEightBit {
            content
                .buttonStyle(.plain)
                .padding(.horizontal, Theme.Spacing.sm)
                .padding(.vertical, 6)
                .foregroundStyle(prominent ? theme.onAccent : theme.textPrimary)
                .background {
                    PixelHardShadowBoxBackground(
                        surface: prominent ? theme.accent : theme.surfaceElevated,
                        shadowColor: theme.pixelOuterBorder.opacity(0.95),
                        offsetX: 2,
                        offsetY: 2
                    )
                }
                .overlay(
                    Rectangle()
                        .inset(by: 1.5)
                        .strokeBorder(
                            prominent ? theme.textPrimary.opacity(0.45) : theme.pixelInnerHighlight,
                            lineWidth: 1.5
                        )
                        .allowsHitTesting(false)
                )
                .overlay(
                    Rectangle()
                        .strokeBorder(theme.pixelOuterBorder, lineWidth: 2)
                        .allowsHitTesting(false)
                )
        } else if theme.isPitWall {
            content
                .buttonStyle(.plain)
                .padding(.horizontal, Theme.Spacing.sm)
                .padding(.vertical, 6)
                .foregroundStyle(prominent ? theme.onAccent : theme.textPrimary)
                .background {
                    ChamferedRectangle(cut: 6)
                        .fill(prominent ? theme.accent : theme.surfaceElevated)
                        .shadow(color: Color.black.opacity(0.38), radius: 6, x: 0, y: 2)
                        .overlay(
                            ChamferedRectangle(cut: 6)
                                .strokeBorder(
                                    prominent ? theme.textPrimary.opacity(0.45) : theme.accent.opacity(0.45),
                                    lineWidth: 1.0
                                )
                        )
                        .allowsHitTesting(false)
                }
        } else if theme.isSolarpunk {
            content
                .buttonStyle(.plain)
                .padding(.horizontal, Theme.Spacing.sm)
                .padding(.vertical, 6)
                .foregroundStyle(prominent ? theme.onAccent : theme.textPrimary)
                .background {
                    Capsule(style: .continuous)
                        .fill(prominent ? theme.accent : theme.surfaceElevated)
                        .shadow(color: theme.cardShadow.color, radius: 6, x: 0, y: 2)
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(
                                    prominent ? theme.solarpunkPollen.opacity(0.55) : theme.solarpunkBrass.opacity(0.60),
                                    lineWidth: 1.15
                                )
                        )
                        .allowsHitTesting(false)
                }
        } else if theme.isArtDeco {
            content
                .buttonStyle(.plain)
                .padding(.horizontal, Theme.Spacing.sm)
                .padding(.vertical, 6)
                .foregroundStyle(prominent ? theme.onAccent : theme.textPrimary)
                .background {
                    ArtDecoSteppedRectangle(step: 4.5)
                        .fill(prominent ? theme.accent : theme.surfaceElevated)
                        .shadow(color: theme.cardShadow.color, radius: 6, x: 0, y: 2)
                        .overlay(
                            ArtDecoSteppedRectangle(step: 4.5)
                                .strokeBorder(
                                    prominent ? ArtDecoPaletteTokens.goldHighlight.opacity(0.85) : theme.artDecoGold.opacity(0.70),
                                    lineWidth: 1.0
                                )
                        )
                        .allowsHitTesting(false)
                }
        } else if theme.isCaliforniaSurf {
            content
                .buttonStyle(.plain)
                .padding(.horizontal, Theme.Spacing.sm)
                .padding(.vertical, 6)
                .foregroundStyle(prominent ? theme.onAccent : theme.textPrimary)
                .background {
                    Capsule(style: .continuous)
                        .fill(prominent ? theme.accent : theme.surfaceElevated)
                        .shadow(color: theme.cardShadow.color, radius: 6, x: 0, y: 2)
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(
                                    prominent ? theme.californiaSurfMustard.opacity(0.75) : theme.californiaSurfMustard.opacity(0.55),
                                    lineWidth: 1.2
                                )
                        )
                        .allowsHitTesting(false)
                }
        } else {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                if prominent {
                    content
                        .buttonStyle(.glassProminent)
                } else {
                    content
                        .buttonStyle(.glass)
                }
            } else {
                fallbackStyled(content)
            }
            #else
            fallbackStyled(content)
            #endif
        }
    }

    @ViewBuilder
    private func fallbackStyled(_ content: Content) -> some View {
        if prominent {
            content
                .buttonStyle(.borderedProminent)
                .tint(theme.accent)
        } else {
            content
                .buttonStyle(.bordered)
                .tint(theme.accent)
        }
    }
}

extension View {
    func vitalLiquidGlass<S: InsettableShape>(
        in shape: S,
        interactive: Bool = true
    ) -> some View {
        modifier(VitalLiquidGlassModifier(shape: shape, interactive: interactive))
    }

    func vitalGlassCircle(interactive: Bool = true) -> some View {
        vitalLiquidGlass(in: Circle(), interactive: interactive)
    }

    func vitalGlassCapsule(interactive: Bool = true) -> some View {
        vitalLiquidGlass(in: Capsule(), interactive: interactive)
    }

    func vitalGlassButtonStyle(prominent: Bool = false) -> some View {
        modifier(VitalGlassActionButtonModifier(prominent: prominent))
    }
}
