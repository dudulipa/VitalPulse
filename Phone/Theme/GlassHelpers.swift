import SwiftUI

/// Container nativo de Liquid Glass (iOS 26+), que funde controles próximos num só material.
/// Nos temas Signature e no iOS 17–25 só repassa o conteúdo.
struct VitalGlassContainer<Content: View>: View {
    @Environment(\.vitalTheme) private var theme
    let spacing: CGFloat?
    @ViewBuilder let content: () -> Content

    init(spacing: CGFloat? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        if #available(iOS 26.0, *), theme.mode.isClassic {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

/// Liquid Glass nativo nos temas clássicos (material translúcido no iOS 17–25) e placa sólida
/// no desenho de cada tema Signature. Só para controles flutuantes: topo, mapa e seletores.
private struct VitalLiquidGlassModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let shape: S
    let interactive: Bool

    func body(content: Content) -> some View {
        switch theme.mode {
        case .light, .darkGray, .megaDark:
            if #available(iOS 26.0, *) {
                content.glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
            } else {
                content.background { materialPlate }
            }
        case .eightBit:
            content
                .background {
                    PixelHardShadowBoxBackground(
                        surface: theme.surfaceElevated,
                        shadowColor: theme.pixelOuterBorder.opacity(0.95)
                    )
                }
                .overlay { PixelFrame(highlight: theme.pixelInnerHighlight) }
        case .pitWall:
            content.background { plate(ChamferedRectangle(cut: 7)) }
        case .solarpunk:
            content.background { plate(shape) }
        case .artDeco:
            content.background {
                plate(ArtDecoSteppedRectangle(step: 5), innerBorder: theme.artDecoGold.opacity(0.26))
            }
        case .californiaSurf:
            content.background {
                plate(shape, innerBorder: theme.californiaSurfTurquoise.opacity(0.24))
            }
        }
    }

    private func plate<P: InsettableShape>(_ form: P, innerBorder: Color = .clear) -> some View {
        form
            .fill(theme.surfaceElevated.opacity(0.96))
            .shadow(color: theme.cardShadow.color, radius: 8, x: 0, y: 3)
            .overlay { form.strokeBorder(theme.controlBorder, lineWidth: 1.1) }
            .overlay { form.inset(by: 2.5).strokeBorder(innerBorder, lineWidth: 0.7) }
            .allowsHitTesting(false)
    }

    private var materialPlate: some View {
        let shadow = theme.cardShadow
        return shape
            .fill(.ultraThinMaterial)
            .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
            .overlay { shape.fill(theme.glassFallbackTint) }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [theme.glassSpecularTop, theme.glassSpecularBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.75
                )
            }
            .allowsHitTesting(false)
    }
}

/// Botões de ação: `.glass` / `.glassProminent` nos temas clássicos (iOS 26+) e placa do tema nos Signature.
private struct VitalGlassActionButtonModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let prominent: Bool

    func body(content: Content) -> some View {
        if !theme.mode.isClassic {
            content.buttonStyle(ThemedPlateButtonStyle(prominent: prominent))
        } else if #available(iOS 26.0, *) {
            if prominent {
                content.buttonStyle(.glassProminent)
            } else {
                content.buttonStyle(.glass)
            }
        } else if prominent {
            content.buttonStyle(.borderedProminent).tint(theme.accent)
        } else {
            content.buttonStyle(.bordered).tint(theme.accent)
        }
    }
}

/// O recuo fica dentro do rótulo para que a placa inteira responda ao toque, não só o texto.
private struct ThemedPlateButtonStyle: ButtonStyle {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    let prominent: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, Theme.Spacing.sm)
            .padding(.vertical, Theme.Spacing.xs)
            .foregroundStyle(labelColor(for: configuration.role))
            .background { plate }
            .overlay {
                if theme.isEightBit {
                    PixelFrame(
                        highlight: prominent ? theme.textPrimary.opacity(0.45) : theme.pixelInnerHighlight,
                        inset: 1.5
                    )
                }
            }
            .contentShape(Rectangle())
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.45)
    }

    private func labelColor(for role: ButtonRole?) -> Color {
        if prominent { return theme.onAccent }
        return role == .destructive ? theme.errorForeground : theme.textPrimary
    }

    @ViewBuilder
    private var plate: some View {
        let fill = prominent ? theme.accent : theme.surfaceElevated
        if theme.isEightBit {
            PixelHardShadowBoxBackground(
                surface: fill,
                shadowColor: theme.pixelOuterBorder.opacity(0.95),
                offsetX: 2,
                offsetY: 2
            )
        } else {
            theme.pillShape
                .fill(fill)
                .shadow(color: theme.cardShadow.color, radius: 6, x: 0, y: 2)
                .overlay { theme.pillShape.strokeBorder(theme.controlBorder, lineWidth: 1.1) }
        }
    }
}

extension View {
    func vitalLiquidGlass<S: InsettableShape>(in shape: S, interactive: Bool = true) -> some View {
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
