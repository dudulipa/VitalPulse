import SwiftUI

// MARK: - Paleta Auxiliar Retro Surf 70s (Índigo Crepúsculo, Laranja Pôr do Sol, Mostarda, Turquesa & Creme)

enum RetroSurfPaletteTokens {
    static let twilight = Color(.sRGB, red: 0x1A / 255.0, green: 0x15 / 255.0, blue: 0x30 / 255.0, opacity: 1.0)
    static let sunsetOrange = Color(.sRGB, red: 0xFF / 255.0, green: 0x6B / 255.0, blue: 0x35 / 255.0, opacity: 1.0)
    static let mustard = Color(.sRGB, red: 0xF7 / 255.0, green: 0xB5 / 255.0, blue: 0x38 / 255.0, opacity: 1.0)
    static let turquoise = Color(.sRGB, red: 0x2E / 255.0, green: 0xC4 / 255.0, blue: 0xB6 / 255.0, opacity: 1.0)
    static let coral = Color(.sRGB, red: 0xE8 / 255.0, green: 0x48 / 255.0, blue: 0x3B / 255.0, opacity: 1.0)
    static let cream = Color(.sRGB, red: 0xFF / 255.0, green: 0xF3 / 255.0, blue: 0xDC / 255.0, opacity: 1.0)
    /// Papel creme de pôster vintage do balão do Coach.
    static let posterPaper = Color(.sRGB, red: 0xFD / 255.0, green: 0xF1 / 255.0, blue: 0xDA / 255.0, opacity: 1.0)
    /// Contorno marrom das ilustrações (pranchas, personagens e ícones).
    static let woodInk = Color(.sRGB, red: 0x3B / 255.0, green: 0x24 / 255.0, blue: 0x16 / 255.0, opacity: 1.0)
}

// MARK: - Faixa Tripla 70s (laranja, mostarda, turquesa — as listras das pranchas retrô)

struct RetroSurfStripes: View {
    var stripeHeight: CGFloat = 2.5
    var spacing: CGFloat = 1.5

    var body: some View {
        VStack(spacing: spacing) {
            Capsule().fill(RetroSurfPaletteTokens.sunsetOrange).frame(height: stripeHeight)
            Capsule().fill(RetroSurfPaletteTokens.mustard).frame(height: stripeHeight)
            Capsule().fill(RetroSurfPaletteTokens.turquoise).frame(height: stripeHeight)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Card Retro Surf (Sombra estritamente em .background)

/// Card de pôster de surf 70s: índigo crepúsculo, cantos arredondados, borda mostarda fina
/// e um decalque com a faixa tripla sobre a borda superior (como a listra de uma prancha).
struct RetroSurfCardBackground: View {
    let surface: Color
    var borderColor: Color = RetroSurfPaletteTokens.mustard.opacity(0.45)
    var tintOverlay: Color? = nil
    var cornerRadius: CGFloat = 18
    var shadowColor: Color = Color.black.opacity(0.5)
    var showStripes: Bool = true

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack(alignment: .topLeading) {
            shape
                .fill(surface)
                .shadow(color: shadowColor, radius: 12, x: 0, y: 5)

            // Brilho quente de fim de tarde no topo do card
            shape.fill(
                LinearGradient(
                    colors: [RetroSurfPaletteTokens.sunsetOrange.opacity(0.06), Color.clear],
                    startPoint: .top,
                    endPoint: .center
                )
            )

            if let tintOverlay {
                shape.fill(
                    LinearGradient(
                        colors: [tintOverlay, tintOverlay.opacity(0.0)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }

            shape.strokeBorder(borderColor, lineWidth: 1.2)

            if showStripes {
                // Centrada na borda superior: invade no máximo ~5pt o card, abaixo do padding do conteúdo.
                RetroSurfStripes(stripeHeight: 2.2, spacing: 1.3)
                    .frame(width: 38)
                    .offset(x: max(cornerRadius, 12) + 4, y: -4.6)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Fundo de Tela (brilho do pôr do sol + linhas de horizonte)

struct RetroSurfSunsetBackground: View {
    var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            let full = Path(CGRect(origin: .zero, size: size))
            context.fill(
                full,
                with: .radialGradient(
                    Gradient(colors: [
                        RetroSurfPaletteTokens.sunsetOrange.opacity(0.13),
                        RetroSurfPaletteTokens.mustard.opacity(0.04),
                        Color.clear
                    ]),
                    center: CGPoint(x: size.width * 0.5, y: 0),
                    startRadius: 0,
                    endRadius: max(size.width, 1) * 1.05
                )
            )

            // Linhas do "sol listrado" 70s, cada vez mais finas rumo ao meio da tela.
            var y: CGFloat = 24
            var thickness: CGFloat = 3.0
            while y < size.height * 0.42 && thickness > 0.3 {
                context.fill(
                    Path(CGRect(x: 0, y: y, width: size.width, height: thickness)),
                    with: .color(RetroSurfPaletteTokens.mustard.opacity(0.035))
                )
                y += 26
                thickness -= 0.4
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Micro-badge Surf Report

struct RetroSurfBadge: View {
    let text: String
    var accent: Color = RetroSurfPaletteTokens.sunsetOrange

    var body: some View {
        HStack(spacing: 5) {
            RetroSurfStripes(stripeHeight: 1.6, spacing: 1.0)
                .frame(width: 10)
            Text(text)
                .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                .tracking(0.9)
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background {
            Capsule(style: .continuous)
                .fill(accent.opacity(0.12))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(RetroSurfPaletteTokens.mustard.opacity(0.55), lineWidth: 0.9)
                )
        }
    }
}

// MARK: - Activity: Balão Pôster de Surf (`SURF COACH • RESUMO DA SEMANA`)

/// Balão de papel creme com contorno marrom das ilustrações e faixa tripla 70s no topo.
/// Mesma geometria do balão Solarpunk, então o rabo aponta para o Coach pelo mesmo `tailTipOffset`.
struct RetroSurfPosterBubbleView<Content: View>: View {
    var tailFraction: Double = 0.30
    @ViewBuilder var content: () -> Content

    static func tailTipOffset(width: CGFloat, tailFraction: Double = 0.30) -> CGFloat {
        SolarpunkGreenhouseBubbleView<EmptyView>.tailTipOffset(width: width, tailFraction: tailFraction)
    }

    var body: some View {
        let shape = SolarpunkGreenhouseBubbleShape(cornerRadius: 18, tailFraction: tailFraction)

        content()
            .padding(.horizontal, 16)
            .padding(.top, 17)
            .padding(.bottom, 25)
            .background {
                ZStack(alignment: .top) {
                    shape
                        .fill(RetroSurfPaletteTokens.posterPaper)
                        .shadow(color: Color.black.opacity(0.42), radius: 12, x: 0, y: 5)
                    shape
                        .stroke(RetroSurfPaletteTokens.woodInk, lineWidth: 1.8)
                    RetroSurfStripes(stripeHeight: 2.4, spacing: 1.4)
                        .padding(.horizontal, 22)
                        .padding(.top, 6)
                }
                .allowsHitTesting(false)
            }
    }
}
