import SwiftUI

// Peças da Cena viva, iguais em Home, Biologia, Stress, Atividade e Bateria:
// cenário fixo, personagem, balão, número gigante e blocos coloridos.

private struct LiveUnitKey: EnvironmentKey {
    static let defaultValue: CGFloat = 1
}

extension EnvironmentValues {
    /// Escala do palco: 1 no iPhone de 402 pt de largura, em que as medidas foram desenhadas.
    var liveUnit: CGFloat {
        get { self[LiveUnitKey.self] }
        set { self[LiveUnitKey.self] = newValue }
    }
}

// MARK: - Página

/// Página rolável: o cenário fica parado e o conteúdo sobe por cima dele, sobre o chão da tela.
struct LiveScenePage<Header: View, Hero: View, Content: View>: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Imagem do cenário.
    let backdrop: String
    /// Puxar para atualizar; `nil` nas folhas.
    var onRefresh: (() async -> Void)?
    @ViewBuilder var header: () -> Header
    @ViewBuilder var hero: () -> Hero
    @ViewBuilder var content: () -> Content

    @State private var unit: CGFloat = 1
    @State private var isScrolled = false

    var body: some View {
        refreshableScroll
            .modifier(ScrolledPastTopModifier(isScrolled: $isScrolled))
            .safeAreaInset(edge: .top, spacing: 0) {
                header()
                    .padding(.horizontal, Theme.Spacing.md)
                    .padding(.vertical, Theme.Spacing.tight)
                    .background { headerFade }
            }
            .overlay(alignment: .bottom) { tabBarFade }
            .background { scenery }
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.width
            } action: { width in
                unit = min(width, 440) / 402
            }
            .environment(\.liveUnit, unit)
    }

    @ViewBuilder
    private var refreshableScroll: some View {
        if let onRefresh {
            scroll.refreshable { await onRefresh() }
        } else {
            scroll
        }
    }

    private var scroll: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                // Acima do chão dos cards, que sobe em degradê por trás do número.
                hero().zIndex(1)
                VStack(alignment: .leading, spacing: Theme.Spacing.md, content: content)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background { ground }
            }
            .padding(.horizontal, Theme.Spacing.md)
            .padding(.bottom, Theme.Sizes.nativeTabScrollBottomPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Chão que vem com os cards e cobre o cenário na rolagem.
    private var ground: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [theme.background.opacity(0), theme.background], startPoint: .top, endPoint: .bottom)
                .frame(height: 150)
            theme.background
        }
        .padding(.top, -150)
        .padding(.horizontal, -Theme.Spacing.md)
        .padding(.bottom, -900)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// O conteúdo se dissolve atrás do relógio e dos botões em vez de colidir com eles.
    private var headerFade: some View {
        LinearGradient(
            stops: [
                .init(color: theme.background, location: 0),
                .init(color: theme.background.opacity(0.9), location: 0.62),
                .init(color: theme.background.opacity(0), location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .padding(.bottom, -22)
        .ignoresSafeArea(edges: .top)
        .opacity(isScrolled ? 1 : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: isScrolled)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Os blocos coloridos escurecem atrás da barra de abas: no vidro sobre laranja o texto claro some.
    @ViewBuilder
    private var tabBarFade: some View {
        if onRefresh != nil {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                LinearGradient(
                    stops: [
                        .init(color: theme.background.opacity(0), location: 0),
                        .init(color: theme.background.opacity(0.78), location: 0.4),
                        .init(color: theme.background.opacity(0.94), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 112)
            }
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private var scenery: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                theme.background
                Image(backdrop)
                    .resizable()
                    .interpolation(theme.assetResolver.usesPixelInterpolation ? .none : .high)
                    .scaledToFill()
                    .frame(width: geo.size.width, height: 716 * unit)
                    .clipped()
                    .id(backdrop)
                    .transition(.opacity)
                LinearGradient(gradient: theme.liveVeil, startPoint: .top, endPoint: .bottom)
                    .frame(height: 874 * unit)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
            .clipped()
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: backdrop)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct ScrolledPastTopModifier: ViewModifier {
    @Binding var isScrolled: Bool

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top > 12
            } action: { _, scrolled in
                isScrolled = scrolled
            }
        } else {
            content
        }
    }
}

// MARK: - Palco

/// Topo da tela: personagem ao fundo, balão ou controles em cima e o número gigante embaixo.
struct LiveStage<Companion: View, Top: View, Bottom: View>: View {
    @Environment(\.liveUnit) private var unit

    /// Altura mínima no iPhone de 402 pt; com letras grandes o palco cresce.
    var height: CGFloat = 494
    @ViewBuilder var companion: () -> Companion
    @ViewBuilder var top: () -> Top
    @ViewBuilder var bottom: () -> Bottom

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            top()
            Spacer(minLength: 0)
            bottom()
        }
        .padding(.top, Theme.Spacing.xs)
        .frame(maxWidth: .infinity, minHeight: height * unit, alignment: .topLeading)
        .background(alignment: .topLeading) { companion() }
    }
}

/// Coluna do balão, à esquerda do personagem.
struct LiveSpeechColumn<Content: View>: View {
    @Environment(\.liveUnit) private var unit
    var width: CGFloat = 206
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm, content: content)
            .frame(width: width * unit, alignment: .leading)
    }
}

// MARK: - Personagem

/// Personagem do cenário, grande e recortado pela tela. Vai como fundo do palco: os pés se dissolvem no chão.
struct LiveCompanion: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.liveUnit) private var unit
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let asset: String
    /// Medidas em pontos do iPhone de 402 pt, contadas do canto superior esquerdo do palco.
    let size: CGSize
    let origin: CGPoint
    /// Altura em que o personagem começa a sumir e em que já sumiu.
    let fade: ClosedRange<CGFloat>
    /// Flutuação suave, parada com Reduzir Movimento.
    var floats = false

    @State private var isUp = false

    /// Folga acima do palco para o cabelo que passa atrás do cabeçalho.
    private static let headroom: CGFloat = 80
    private static let depth: CGFloat = 680

    var body: some View {
        ThemedSpriteImage(name: asset, usesPixelInterpolation: theme.assetResolver.usesPixelInterpolation)
            .frame(width: size.width * unit, height: size.height * unit)
            .offset(x: origin.x * unit, y: (origin.y + Self.headroom) * unit + (floats ? (isUp ? -4 : 4) : 0))
            .frame(width: 900 * unit, height: Self.depth * unit, alignment: .topLeading)
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .black, location: Self.location(fade.lowerBound)),
                        .init(color: .black.opacity(0.35), location: Self.location((fade.lowerBound + 2 * fade.upperBound) / 3)),
                        .init(color: .clear, location: Self.location(fade.upperBound))
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .offset(x: -Theme.Spacing.md, y: -Self.headroom * unit)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear(perform: startFloating)
            .onDisappear { isUp = false }
            .onChange(of: reduceMotion) { _, isReduced in
                if isReduced { isUp = false } else { startFloating() }
            }
    }

    private static func location(_ y: CGFloat) -> CGFloat {
        min(max((y + headroom) / depth, 0), 1)
    }

    private func startFloating() {
        guard floats, !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { isUp = true }
    }
}

/// Treinador do tema, posicionado pela cabeça: mais perto na Atividade, mais longe na Bateria.
struct LiveCoach: View {
    enum Pose { case home, activity, battery }

    @Environment(\.vitalTheme) private var theme
    let pose: Pose

    var body: some View {
        let spot = LiveCoachSpot.forMode(theme.mode)
        let (scale, shift, fade): (CGFloat, CGSize, ClosedRange<CGFloat>) = switch pose {
        // O fim do degradê nunca passa do palco: o personagem não pode cair sobre os cards.
        case .home: (1, .zero, 215...500)
        case .activity: (1.34, CGSize(width: 28, height: 40), 250...500)
        case .battery: (0.86, CGSize(width: 60, height: -44), 110...226)
        }
        let height = spot.height * scale
        let width = height * spot.aspect
        LiveCompanion(
            asset: theme.assetResolver.activityCoachAsset,
            size: CGSize(width: width, height: height),
            origin: CGPoint(
                x: spot.position.x + shift.width - spot.head.x * width,
                y: spot.position.y + shift.height - spot.head.y * height
            ),
            fade: fade
        )
    }
}

// MARK: - Balão de fala

/// Balão branco com a ponta voltada para o personagem à direita.
private struct LiveBubbleShape: Shape {
    let base: ThemedPillShape
    let isPixel: Bool

    func path(in rect: CGRect) -> Path {
        var path = base.path(in: rect)
        let x = rect.maxX
        let y = rect.maxY - 22
        if isPixel {
            path.addRect(CGRect(x: x, y: y - 12, width: 6, height: 18))
            path.addRect(CGRect(x: x + 6, y: y - 6, width: 6, height: 12))
            path.addRect(CGRect(x: x + 12, y: y, width: 6, height: 6))
        } else {
            path.move(to: CGPoint(x: x - 2, y: y - 14))
            path.addLine(to: CGPoint(x: x + 17, y: y + 8))
            path.addLine(to: CGPoint(x: x - 2, y: y + 6))
            path.closeSubpath()
        }
        return path
    }
}

extension View {
    func liveSpeechBubble() -> some View { modifier(LiveSpeechBubbleModifier()) }

    /// Números e palavras de destaque no desenho do tema, com o mesmo teto de Dynamic Type do app.
    func liveDisplay(_ size: CGFloat) -> some View { modifier(LiveFontModifier(size: size, isDisplay: true, weight: .heavy)) }

    /// Rótulos curtos da cena, legíveis em todos os temas.
    func liveLabel(_ size: CGFloat, weight: Font.Weight = .bold) -> some View {
        modifier(LiveFontModifier(size: size, isDisplay: false, weight: weight))
    }
}

private struct LiveSpeechBubbleModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, Theme.Spacing.cardHorizontal)
            .padding(.vertical, Theme.Spacing.rowVertical)
            .background {
                let shape = LiveBubbleShape(base: theme.blockShape(20), isPixel: theme.isEightBit)
                ZStack {
                    // O contorno vai por trás do preenchimento: só a metade de fora aparece, sem riscar a ponta.
                    if !theme.mode.isClassic {
                        shape.stroke(theme.isEightBit ? theme.liveInk : theme.accent, lineWidth: theme.isEightBit ? 6 : 4)
                    }
                    shape.fill(theme.liveBubble)
                }
                .shadow(color: .black.opacity(0.22), radius: 12, x: 0, y: 5)
            }
            .contentShape(Rectangle())
    }
}

private struct LiveFontModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1
    let size: CGFloat
    let isDisplay: Bool
    let weight: Font.Weight

    func body(content: Content) -> some View {
        let scaled = size * min(typeScale, Theme.Typography.maxTypeScale)
        content.font(isDisplay ? theme.liveDisplayFont(scaled) : .system(size: scaled, weight: weight, design: .rounded))
    }
}

// MARK: - Número gigante

/// Número que resume a tela, com a palavra de estado na cor da cena e uma linha de apoio.
struct LiveHeroNumber<Detail: View>: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.liveUnit) private var unit
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let value: String
    let word: String
    var wordColor: Color?
    var size: CGFloat = 128
    /// Palavra embaixo do número, quando o personagem ocupa o lado direito.
    var isStacked = false
    @ViewBuilder var detail: () -> Detail

    var body: some View {
        let points = size * unit
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.xs))
            : AnyLayout(HStackLayout(alignment: .lastTextBaseline, spacing: 12))

        layout {
            // O último algarismo fica sem aperto: o aperto encurta a caixa do texto e cortava a borda do "6".
            Text("\(Text(value.dropLast()).tracking(theme.isEightBit ? -points * 0.05 : -points * 0.03))\(Text(value.suffix(1)))")
                .font(theme.liveDisplayFont(points))
                .monospacedDigit()
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.45)
                .contentTransition(reduceMotion ? .identity : .numericText())
                // A caixa da fonte sobra em cima e embaixo dos algarismos.
                .padding(.vertical, -points * 0.13)
                .layoutPriority(1)

            VStack(alignment: .leading, spacing: 2) {
                // Em Silkscreen a palavra não cabe ao lado do número: no 8-Bit ela fica na fonte arredondada.
                Text(word)
                    .font(theme.isEightBit ? .system(size: 30 * unit, weight: .heavy, design: .rounded) : theme.liveDisplayFont(32 * unit))
                    .foregroundStyle(wordColor ?? theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                detail()
                    .liveLabel(15, weight: .semibold)
                    .foregroundStyle(theme.textPrimary)
                    .multilineTextAlignment(.leading)
            }
        }
        .shadow(color: theme.background.opacity(0.7), radius: 10, x: 0, y: 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Blocos coloridos

/// Bloco de cor cheia com um número e o seu progresso, em anel ou em barra.
struct LiveTile: View {
    /// `icon`: bloco sem meta, em que um anel cheio pela metade não diria nada.
    enum Gauge { case ring, bar, icon }

    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let title: String
    let value: String
    var caption: String?
    let symbol: String
    /// Desenho do tema no lugar do símbolo.
    var sprite: String?
    let tint: LiveTint
    /// 0 a 1; `nil` deixa só a trilha.
    var progress: Double?
    var gauge: Gauge = .ring
    var isDone = false
    let action: () -> Void

    var body: some View {
        let ink = theme.liveInk
        Button(action: action) {
            Group {
                switch gauge {
                case .ring, .icon: ringLayout
                case .bar: barLayout
                }
            }
            .foregroundStyle(ink)
            .padding(Theme.Spacing.cardHorizontal)
            .frame(maxWidth: .infinity, minHeight: gauge == .bar ? 116 : 136, maxHeight: .infinity, alignment: .topLeading)
            .background { LiveBlock(fill: theme.liveFill(tint)) }
            .contentShape(Rectangle())
        }
        .buttonStyle(LivePressStyle())
        .accessibilityElement(children: .combine)
    }

    private var ringLayout: some View {
        VStack(alignment: .leading, spacing: 2) {
            ZStack {
                if gauge == .icon {
                    Circle().fill(theme.liveInk.opacity(0.14)).padding(-3.5)
                } else {
                    Circle().stroke(theme.liveInk.opacity(0.18), lineWidth: 7)
                    Circle()
                        .trim(from: 0, to: clamped)
                        .stroke(theme.liveInk, style: StrokeStyle(lineWidth: 7, lineCap: hasSharpCaps ? .butt : .round))
                        .rotationEffect(.degrees(-90))
                        .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.82), value: clamped)
                }
                if let sprite {
                    ThemedSpriteImage(name: sprite, usesPixelInterpolation: theme.assetResolver.usesPixelInterpolation)
                        .frame(width: 27, height: 27)
                } else {
                    LiveIcon(symbol: symbol)
                }
            }
            .frame(width: 45, height: 45)
            .padding(3.5)
            .padding(.bottom, Theme.Spacing.xs)

            Spacer(minLength: 0)
            texts
        }
    }

    private var barLayout: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: Theme.Spacing.xxs) {
                Text(title).liveLabel(15)
                Spacer(minLength: Theme.Spacing.xxs)
                LiveIcon(symbol: isDone ? "checkmark" : symbol)
            }
            theme.liveValue(value, size: 25).liveDisplay(25).monospacedDigit()
            if let caption {
                Text(caption).liveLabel(13, weight: .semibold)
            }
            Spacer(minLength: Theme.Spacing.tight)
            GeometryReader { geo in
                let shape = theme.pillShape
                shape.fill(theme.liveInk.opacity(0.18))
                shape
                    .fill(theme.liveInk)
                    .frame(width: clamped > 0 ? max(8, geo.size.width * clamped) : 0)
                    .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.82), value: clamped)
            }
            .frame(height: 8)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: 0) {
            theme.liveValue(value, size: 25)
                .liveDisplay(25)
                .monospacedDigit()
                .contentTransition(reduceMotion ? .identity : .numericText())
            Text(title).liveLabel(14)
            if let caption {
                Text(caption).liveLabel(12, weight: .semibold).opacity(0.82)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private var clamped: Double { min(max(progress ?? 0, 0), 1) }
    private var hasSharpCaps: Bool { theme.isEightBit || theme.isPitWall || theme.isArtDeco }
}

/// Blocos lado a lado com a mesma altura; em coluna nos tamanhos de acessibilidade.
struct LiveTileRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ViewBuilder var content: () -> Content

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Theme.Spacing.xs))
            : AnyLayout(HStackLayout(spacing: Theme.Spacing.xs))
        layout { content() }
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Fundo dos blocos: cor cheia, com a moldura RPG no 8-Bit e o filete no Art Déco.
struct LiveBlock: View {
    @Environment(\.vitalTheme) private var theme
    let fill: Color
    var cornerRadius: CGFloat = 24

    var body: some View {
        let shape = theme.blockShape(cornerRadius)
        if theme.isEightBit {
            PixelHardShadowBoxBackground(surface: fill, shadowColor: theme.pixelOuterBorder)
                .overlay { Rectangle().inset(by: 3).strokeBorder(.white.opacity(0.38), lineWidth: 2) }
        } else if theme.isArtDeco {
            shape.fill(fill).overlay { shape.inset(by: 4).strokeBorder(theme.liveInk.opacity(0.32), lineWidth: 1) }
        } else {
            shape.fill(fill)
        }
    }
}

/// Ícone de bloco colorido: vetor do app em tinta escura, ou o sprite no 8-Bit.
struct LiveIcon: View {
    @Environment(\.vitalTheme) private var theme
    let symbol: String

    var body: some View {
        if theme.isEightBit, let sprite = PixelAsset.forSymbol(symbol) {
            PixelSpriteView(sprite, size: 24)
        } else {
            VitalSymbol(symbol).font(Theme.Typography.headline)
        }
    }
}

/// Selo redondo de cor cheia com ícone em tinta escura, para listas.
struct LiveIconBadge: View {
    @Environment(\.vitalTheme) private var theme
    let symbol: String
    let tint: LiveTint
    var diameter: CGFloat = 42

    var body: some View {
        LiveIcon(symbol: symbol)
            .foregroundStyle(theme.liveInk)
            .frame(width: diameter, height: diameter)
            .background(theme.liveFill(tint), in: theme.isEightBit ? AnyShape(Rectangle()) : AnyShape(Circle()))
            .accessibilityHidden(true)
    }
}

struct LivePressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.86 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Título de card ou seção, com um apoio opcional à direita.
struct LiveSectionTitle<Trailing: View>: View {
    @Environment(\.vitalTheme) private var theme
    let text: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
            Text(theme.isPitWall ? text.uppercased() : text)
                .liveDisplay(theme.isPitWall || theme.isEightBit ? 17 : 20)
                .foregroundStyle(theme.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Theme.Spacing.xs)
            trailing()
        }
    }
}

extension LiveSectionTitle where Trailing == EmptyView {
    init(text: String) {
        self.init(text: text) { EmptyView() }
    }
}
