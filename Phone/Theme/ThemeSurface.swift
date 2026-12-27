import Charts
import SwiftUI

// Superfícies compartilhadas pelos 8 temas: a geometria de cada tema mora aqui, não nas telas.
// Regra de renderização: a sombra vive sempre na forma de fundo. Aplicada ao container,
// ela é desenhada também em volta de textos e ícones e os deixa borrados.

// MARK: - Cards

enum CardStyle {
    /// Superfície lisa. `fill` e `border` substituem as cores padrão do tema.
    case plain(fill: Color? = nil, border: Color? = nil, lineWidth: CGFloat = Theme.Sizes.borderWidth)
    /// Véu e borda na cor de destaque.
    case tinted(Color)
    /// Véu leve e borda discreta, para cards de métrica.
    case soft(Color)
}

/// Cores do card já resolvidas para o par estilo × tema.
private struct CardPaint {
    let surface: Color
    let border: Color
    let veil: Color?
    /// Miras do Pit Wall, cantoneiras do Solarpunk e losango do Art Déco.
    let ornament: Color
    let lineWidth: CGFloat
    /// Véu e borda em degradê dos temas clássicos, no lugar de `veil` e `border`.
    let gradients: (veil: LinearGradient, border: LinearGradient)?

    init(_ style: CardStyle, theme: ThemePalette) {
        switch style {
        case .plain(let fill, let custom, let width):
            surface = fill ?? theme.surface
            border = custom ?? (theme.isEightBit ? theme.pixelInnerHighlight : theme.border)
            veil = nil
            lineWidth = width
            gradients = nil
            switch theme.mode {
            case .solarpunk: ornament = theme.solarpunkBrass.opacity(0.68)
            case .artDeco: ornament = custom ?? theme.artDecoGold
            default: ornament = theme.accent.opacity(0.30)
            }

        case .tinted(let tint):
            surface = theme.surface
            lineWidth = Theme.Sizes.borderWidth
            gradients = (theme.tintedCardFill(for: tint), theme.tintedCardBorder(for: tint))
            switch theme.mode {
            case .light, .darkGray, .megaDark:
                (veil, border, ornament) = (nil, theme.border, tint)
            case .eightBit:
                (veil, border, ornament) = (tint.opacity(0.10), tint.opacity(0.85), tint)
            case .pitWall:
                (veil, border, ornament) = (tint.opacity(0.11), tint.opacity(0.55), tint.opacity(0.45))
            case .solarpunk:
                (veil, border, ornament) = (tint.opacity(0.10), tint.opacity(0.62), tint.opacity(0.65))
            case .artDeco:
                (veil, border, ornament) = (tint.opacity(0.09), theme.artDecoGold.opacity(0.70), tint.opacity(0.90))
            case .californiaSurf:
                (veil, border, ornament) = (tint.opacity(0.10), tint.opacity(0.55), tint)
            }

        case .soft(let tint):
            surface = theme.surface
            lineWidth = Theme.Sizes.softBorderWidth
            gradients = (theme.softMetricCardFill(for: tint), theme.softMetricCardBorder(for: tint))
            switch theme.mode {
            case .light, .darkGray, .megaDark:
                (veil, border, ornament) = (nil, theme.border, tint)
            case .eightBit:
                (veil, border, ornament) = (tint.opacity(0.08), theme.pixelInnerHighlight, tint)
            case .pitWall:
                (veil, border, ornament) = (tint.opacity(0.09), tint.opacity(0.42), tint.opacity(0.38))
            case .solarpunk:
                let brass = theme.solarpunkBrass
                (veil, border, ornament) = (tint.opacity(0.08), brass.opacity(0.55), brass.opacity(0.68))
            case .artDeco:
                let gold = theme.artDecoGold
                (veil, border, ornament) = (tint.opacity(0.08), gold.opacity(0.64), gold)
            case .californiaSurf:
                (veil, border, ornament) = (tint.opacity(0.08), theme.border, tint)
            }
        }
    }
}

private struct CardSurfaceModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let style: CardStyle
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let paint = CardPaint(style, theme: theme)
        content
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { backdrop(paint) }
            .overlay { outline(paint) }
    }

    @ViewBuilder
    private func backdrop(_ paint: CardPaint) -> some View {
        let shadow = theme.cardShadow
        switch theme.mode {
        case .light, .darkGray, .megaDark:
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            ZStack {
                shape
                    .fill(paint.surface)
                    .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
                if let gradients = paint.gradients {
                    shape.fill(gradients.veil)
                }
            }
        case .eightBit:
            PixelHardShadowBoxBackground(
                surface: paint.surface,
                shadowColor: shadow.color,
                tintOverlay: paint.veil
            )
        case .pitWall:
            PitWallCardBackground(
                surface: paint.surface,
                borderColor: paint.border,
                tintOverlay: paint.veil,
                shadowColor: shadow.color,
                crosshairColor: paint.ornament
            )
        case .solarpunk:
            SolarpunkCardBackground(
                surface: paint.surface,
                borderColor: paint.border,
                tintOverlay: paint.veil,
                cornerRadius: min(cornerRadius, 18),
                shadowColor: shadow.color,
                ornamentColor: paint.ornament
            )
        case .artDeco:
            ArtDecoCardBackground(
                surface: paint.surface,
                borderColor: paint.border,
                tintOverlay: paint.veil,
                shadowColor: shadow.color,
                diamondColor: paint.ornament
            )
        case .californiaSurf:
            CaliforniaSurfCardBackground(
                surface: paint.surface,
                borderColor: paint.border,
                tintOverlay: paint.veil,
                cornerRadius: min(cornerRadius, 20),
                shadowColor: shadow.color
            )
        }
    }

    /// Só o 8-Bit e os temas clássicos traçam a borda por cima do conteúdo; os ilustrados já a trazem no fundo.
    @ViewBuilder
    private func outline(_ paint: CardPaint) -> some View {
        switch theme.mode {
        case .light, .darkGray, .megaDark:
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    paint.gradients.map { AnyShapeStyle($0.border) } ?? AnyShapeStyle(paint.border),
                    lineWidth: paint.lineWidth
                )
                .allowsHitTesting(false)
        case .eightBit:
            PixelFrame(highlight: paint.border)
        case .pitWall, .solarpunk, .artDeco, .californiaSurf:
            EmptyView()
        }
    }
}

extension View {
    func vitalCard(
        _ style: CardStyle = .plain(),
        horizontalPadding: CGFloat,
        verticalPadding: CGFloat,
        cornerRadius: CGFloat = Theme.Radius.card
    ) -> some View {
        modifier(CardSurfaceModifier(
            style: style,
            horizontalPadding: horizontalPadding,
            verticalPadding: verticalPadding,
            cornerRadius: cornerRadius
        ))
    }

    func vitalCard(
        _ style: CardStyle = .plain(),
        padding: CGFloat = Theme.Spacing.md,
        cornerRadius: CGFloat = Theme.Radius.card
    ) -> some View {
        vitalCard(style, horizontalPadding: padding, verticalPadding: padding, cornerRadius: cornerRadius)
    }

    /// Card sem recuo próprio, para listas cujas linhas já trazem o seu.
    func vitalGroupedContainer() -> some View {
        vitalCard(padding: 0, cornerRadius: Theme.Radius.grouped)
    }

    /// Linha de formulário dentro de um card. `bordered` marca campos de texto.
    func vitalInsetRow(bordered: Bool = false) -> some View {
        modifier(InsetRowModifier(bordered: bordered))
    }
}

private struct InsetRowModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let bordered: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(
            cornerRadius: VitalTheme.Radii.adaptive(Theme.Radius.sm, for: theme.mode),
            style: .continuous
        )
        content
            .padding(Theme.Spacing.sm)
            .background(theme.surfaceElevated, in: shape)
            .overlay {
                if bordered { shape.strokeBorder(theme.border, lineWidth: Theme.Sizes.borderWidth) }
            }
    }
}

// MARK: - 8-Bit

/// Fundo de janela RPG: a sombra dura é um retângulo deslocado atrás do preenchimento.
struct PixelHardShadowBoxBackground: View {
    let surface: Color
    let shadowColor: Color
    var tintOverlay: Color? = nil
    var offsetX: CGFloat = 3
    var offsetY: CGFloat = 3

    var body: some View {
        ZStack {
            Rectangle()
                .fill(shadowColor)
                .offset(x: offsetX, y: offsetY)
            Rectangle()
                .fill(surface)
            if let tintOverlay {
                Rectangle()
                    .fill(tintOverlay)
            }
        }
        .allowsHitTesting(false)
    }
}

/// Moldura dupla das janelas RPG: contorno externo de 2 pt e filete interno de 1,5 pt.
struct PixelFrame: View {
    @Environment(\.vitalTheme) private var theme
    let highlight: Color
    var inset: CGFloat = 2

    var body: some View {
        ZStack {
            Rectangle()
                .inset(by: inset)
                .strokeBorder(highlight, lineWidth: 1.5)
            Rectangle()
                .strokeBorder(theme.pixelOuterBorder, lineWidth: 2)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Pílulas, botões e seletores

/// Forma dos controles compactos no idioma de cada tema: bloco, chanfro, degrau ou cápsula.
/// Com `cornerRadius`, vira bloco: canto arredondado no lugar da cápsula e corte maior nos temas de canto vivo.
struct ThemedPillShape: InsettableShape {
    let mode: AppThemeMode
    var cornerRadius: CGFloat?
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> ThemedPillShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        switch mode {
        case .eightBit:
            return Rectangle().inset(by: insetAmount).path(in: rect)
        case .pitWall:
            return ChamferedRectangle(cut: cornerRadius == nil ? 6 : 12, insetAmount: insetAmount).path(in: rect)
        case .artDeco:
            return ArtDecoSteppedRectangle(step: cornerRadius == nil ? 5 : 8, insetAmount: insetAmount).path(in: rect)
        case .light, .darkGray, .megaDark, .solarpunk, .californiaSurf:
            if let cornerRadius {
                return RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).inset(by: insetAmount).path(in: rect)
            }
            return Capsule(style: .continuous).inset(by: insetAmount).path(in: rect)
        }
    }
}

extension ThemePalette {
    var pillShape: ThemedPillShape { ThemedPillShape(mode: mode) }

    func blockShape(_ cornerRadius: CGFloat = 26) -> ThemedPillShape {
        ThemedPillShape(mode: mode, cornerRadius: cornerRadius)
    }

    /// Borda dos controles dos temas ilustrados: ciano no Pit Wall, latão, ouro e mostarda nos demais.
    var controlBorder: Color {
        switch mode {
        case .solarpunk: return solarpunkBrass.opacity(0.62)
        case .artDeco: return artDecoGold.opacity(0.72)
        case .californiaSurf: return californiaSurfMustard.opacity(0.58)
        case .light, .darkGray, .megaDark, .eightBit, .pitWall: return accent.opacity(0.45)
        }
    }

    /// Segunda cor dos degradês de anéis e barras: pólen, ouro e mostarda. Os demais temas usam cor única.
    var signatureSecondary: Color? {
        switch mode {
        case .solarpunk: return solarpunkPollen
        case .artDeco: return artDecoGold
        case .californiaSurf: return californiaSurfMustard
        case .light, .darkGray, .megaDark, .eightBit, .pitWall: return nil
        }
    }

    /// Curva dos gráficos: degraus no 8-Bit, segmentos retos no Pit Wall, orgânica no Solarpunk e no Surf.
    var chartInterpolation: InterpolationMethod {
        switch mode {
        case .eightBit: return .stepCenter
        case .pitWall: return .linear
        case .solarpunk, .californiaSurf: return .catmullRom
        case .light, .darkGray, .megaDark, .artDeco: return .monotone
        }
    }
}

/// "Fechar" das barras de ferramentas. Sem placa própria: a barra do iOS 26 já desenha o vidro em volta.
struct SheetCloseButton: View {
    @Environment(\.vitalTheme) private var theme
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VitalSymbol("xmark")
                .font(Theme.Typography.captionBold)
                .foregroundStyle(theme.textPrimary)
        }
        .accessibilityLabel("Fechar")
    }
}

// MARK: - Marcador de gráfico

/// Ponto de leitura dos gráficos: bloco no 8-Bit, mira no Pit Wall, esfera com latão no Solarpunk,
/// losango no Art Déco, sol no Surf e disco nos clássicos.
struct ThemedChartMarker: View {
    @Environment(\.vitalTheme) private var theme
    let color: Color
    var size: CGFloat = 10
    /// Halo em volta, para destacar o ponto atual.
    var glows: Bool = false

    /// Abaixo de 9 pt o anel interno comeria o ponto inteiro.
    private var hasCore: Bool { size >= 9 }

    var body: some View {
        ZStack {
            if glows, !theme.isEightBit, !theme.isCaliforniaSurf {
                shape(AnyShapeStyle(color.opacity(0.28)))
                    .frame(width: size * 1.8, height: size * 1.8)
            }
            switch theme.mode {
            case .eightBit:
                Rectangle()
                    .fill(color)
                    .overlay {
                        if hasCore { Rectangle().inset(by: 1.5).strokeBorder(theme.rangeIndicatorDotCenter, lineWidth: 1.5) }
                    }
                    .overlay { Rectangle().strokeBorder(theme.pixelOuterBorder, lineWidth: 1.25) }
            case .pitWall:
                Rectangle()
                    .fill(theme.surface)
                    .overlay { Rectangle().strokeBorder(color, lineWidth: 1.75) }
                    .rotationEffect(.degrees(45))
                    .scaleEffect(0.85)
            case .solarpunk:
                Circle()
                    .fill(RadialGradient(
                        colors: [SolarpunkPaletteTokens.creamInk, color],
                        center: UnitPoint(x: 0.35, y: 0.30),
                        startRadius: 0.5,
                        endRadius: size * 0.55
                    ))
                    .overlay { Circle().strokeBorder(theme.solarpunkBrass, lineWidth: 1.25) }
            case .artDeco:
                ArtDecoDiamondShape()
                    .fill(ArtDecoPaletteTokens.goldHighlight)
                    .overlay { ArtDecoDiamondShape().strokeBorder(ArtDecoPaletteTokens.obsidianInk, lineWidth: 1.25) }
            case .californiaSurf:
                CaliforniaSurfSunMarker(size: size * 1.6, core: color)
            case .light, .darkGray, .megaDark:
                Circle()
                    .fill(color)
                    .overlay {
                        if hasCore { Circle().strokeBorder(theme.rangeIndicatorDotCenter, lineWidth: 1.75) }
                    }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func shape(_ style: AnyShapeStyle) -> some View {
        switch theme.mode {
        case .pitWall, .artDeco: ArtDecoDiamondShape().fill(style)
        default: Circle().fill(style)
        }
    }
}

extension ThemePalette {
    /// Traço das curvas: cantos vivos no 8-Bit e no Pit Wall, arredondados nos demais.
    func chartLineStyle(width: CGFloat = Theme.Sizes.chartLineWidth, dash: [CGFloat] = []) -> StrokeStyle {
        let isSharp = isEightBit || isPitWall
        return StrokeStyle(lineWidth: width, lineCap: isSharp ? .square : .round, lineJoin: isSharp ? .miter : .round, dash: dash)
    }

    func chartGridStyle(dash: [CGFloat] = []) -> StrokeStyle {
        StrokeStyle(lineWidth: Theme.Sizes.borderWidth, dash: isEightBit ? [2, 3] : dash)
    }
}

// MARK: - Selo autoral

/// Selo dos temas ilustrados acima do insight da Home, do palco de Stress e do gráfico da Bateria;
/// vazio nos demais temas.
struct SignatureBadge: View {
    enum Topic { case insight, stress, energy }

    @Environment(\.vitalTheme) private var theme
    let topic: Topic
    let accent: Color

    var body: some View {
        switch theme.mode {
        case .pitWall:
            PitWallTelemetryTag(text: text(insight: "ERS // CARGA", stress: "THM // STRESS", energy: "ERS // ENERGIA"), accent: accent)
        case .solarpunk:
            SolarpunkBioBadge(text: text(insight: "BIO-LAB • INSIGHT", stress: "ESTUFA • ESTRESSE", energy: "BIO-LAB • ENERGIA"), accent: accent)
        case .artDeco:
            ArtDecoGildedBadge(text: text(insight: "ART DÉCO • INSIGHT", stress: "ART DÉCO • ESTRESSE", energy: "ART DÉCO • ENERGIA"))
        case .californiaSurf:
            CaliforniaSurfBadge(
                text: text(insight: "SURF REPORT • INSIGHT", stress: "SURF REPORT • ESTRESSE", energy: "SURF REPORT • ENERGIA"),
                accent: topic == .stress ? theme.californiaSurfMustard : accent
            )
        case .light, .darkGray, .megaDark, .eightBit:
            EmptyView()
        }
    }

    private func text(insight: String, stress: String, energy: String) -> String {
        switch topic {
        case .insight: return insight
        case .stress: return stress
        case .energy: return energy
        }
    }
}

// MARK: - Barra de progresso

/// Barra horizontal de progresso no desenho de cada tema, com marcador opcional de meta.
struct ThemedProgressBar: View {
    @Environment(\.vitalTheme) private var theme
    let progress: Double
    let tint: Color
    var endTint: Color?
    var height: CGFloat = 6
    var targetFraction: Double?

    var body: some View {
        switch theme.mode {
        case .eightBit:
            PixelLinearHPBarView(progress: progress, tint: tint, segmentCount: 12, height: height, targetFraction: targetFraction)
        case .pitWall:
            PitWallSectorProgressBarView(progress: progress, tint: tint, height: height, targetFraction: targetFraction)
        case .solarpunk:
            SolarpunkOrganicProgressBarView(progress: progress, tint: tint, endTint: endTint, height: height, targetFraction: targetFraction)
        case .artDeco:
            ArtDecoSteppedProgressBarView(progress: progress, tint: tint, endTint: endTint, height: height, targetFraction: targetFraction)
        case .californiaSurf:
            CaliforniaSurfStripedProgressBarView(progress: progress, tint: tint, endTint: endTint, height: height, targetFraction: targetFraction)
        case .light, .darkGray, .megaDark:
            capsuleBar
        }
    }

    private var capsuleBar: some View {
        let clamped = min(max(progress, 0), 1)
        let totalHeight = targetFraction == nil ? height : height + 4
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(theme.ringTrack)
                    .frame(height: height)
                Capsule()
                    .fill(LinearGradient(colors: [tint, endTint ?? tint], startPoint: .leading, endPoint: .trailing))
                    .frame(width: clamped > 0 ? max(height, geo.size.width * clamped) : 0, height: height)
                if let targetFraction {
                    Capsule()
                        .fill(theme.textPrimary.opacity(0.75))
                        .frame(width: 2, height: totalHeight)
                        .offset(x: geo.size.width * min(max(targetFraction, 0), 1) - 1)
                }
            }
            .frame(height: totalHeight)
        }
        .frame(height: totalHeight)
    }
}

// MARK: - Aparência

extension View {
    /// Paleta, esquema de cores e idioma do app de uma vez. Sheets não herdam o esquema de cores
    /// de quem as abre, então cada uma aplica este modificador. `scene` tinge a folha com a cor da tela de origem.
    func vitalAppearance(_ mode: AppThemeMode, scene: LiveScene? = nil) -> some View {
        environment(\.vitalTheme, scene.map { ThemePalette.forMode(mode).live($0) } ?? .forMode(mode))
            .environment(\.locale, Locale(identifier: "pt_BR"))
            .preferredColorScheme(mode.preferredColorScheme)
    }
}
