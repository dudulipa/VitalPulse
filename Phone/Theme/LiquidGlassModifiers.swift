import SwiftUI

/// Container seguro de Liquid Glass compatível com iOS 17.0+ até iOS 26+.
struct VitalGlassContainer<Content: View>: View {
    let spacing: CGFloat?
    @ViewBuilder let content: () -> Content

    init(spacing: CGFloat? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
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

/// Modificador híbrido de Liquid Glass (somente para dock, navegação e controles flutuantes).
/// - iOS 26+ (SDK Xcode 26): usa `.glassEffect(.regular.interactive(), in: shape)` nativo.
/// - iOS 17–18 (fallback): `.ultraThinMaterial` + tint sutil + borda especular 0.75pt + sombra suave.
private struct VitalLiquidGlassModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let shape: S
    let interactive: Bool

    func body(content: Content) -> some View {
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

    private func fallbackGlass(_ content: Content) -> some View {
        let shadow = Theme.Shadow.card(for: colorScheme)
        return content
            .background(.ultraThinMaterial, in: shape)
            .overlay(
                shape.fill(VitalTheme.Palette.glassFallbackTint)
                    .allowsHitTesting(false)
            )
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            VitalTheme.Palette.glassSpecularTop,
                            VitalTheme.Palette.glassSpecularBottom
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

extension View {
    func vitalLiquidGlass<S: InsettableShape>(
        in shape: S,
        interactive: Bool = true
    ) -> some View {
        modifier(VitalLiquidGlassModifier(shape: shape, interactive: interactive))
    }
}
