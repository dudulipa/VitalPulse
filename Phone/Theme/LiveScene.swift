import SwiftUI

// Cena viva: cada tela principal tem um cenário e tinge o tema ativo com a cor dele.
// As cores saem de hex puro para o teste de contraste valer nos 8 temas.

/// Cores cheias dos blocos, na ordem da paleta de cada tema.
enum LiveTint: Int, CaseIterable, Sendable {
    case gold, orange, sky, mint, violet, coral

    /// Preenchimento dos blocos. Claro o bastante para a tinta escura `ThemePalette.liveInkHex` em qualquer tema.
    func fillHex(for mode: AppThemeMode) -> UInt32 {
        let row: [UInt32]
        switch mode {
        case .light, .darkGray, .megaDark: row = [0xFFD24A, 0xFFA94D, 0x74C7FF, 0x5BE7A9, 0xB9A5FF, 0xFF8A75]
        case .eightBit: row = [0xFFD84D, 0xFF8F6B, 0x6BB8FF, 0x5DE38A, 0xB79BFF, 0xFF7C85]
        case .pitWall: row = [0xFFC531, 0xFF8B5C, 0x5FE3FF, 0x5BE7A9, 0xB9A0FF, 0xFF7A5C]
        case .solarpunk: row = [0xF2D15C, 0xF2B45C, 0x8FD8E8, 0xA5E887, 0xC9B6F2, 0xF0957A]
        case .artDeco: row = [0xE9C46A, 0xE9B872, 0xA9C8F0, 0x7FD6BE, 0xCDB6EA, 0xEB9A86]
        case .californiaSurf: row = [0xFFB14A, 0xFF9A5C, 0x5FE0CF, 0x9BE59A, 0xF5A9C4, 0xFF8466]
        }
        return row[rawValue]
    }

    /// Texto e traço sobre o chão da tela. No papel do tema Claro a cor cheia não teria contraste.
    func inkHex(for mode: AppThemeMode) -> UInt32 {
        guard mode == .light else { return fillHex(for: mode) }
        let row: [UInt32] = [0x855600, 0xA04600, 0x0A5FA8, 0x0A6E46, 0x5F3CC4, 0xB53522]
        return row[rawValue]
    }
}

enum LiveScene: Equatable, Sendable {
    case home, biology, activity
    case stress(StressMoodLevel?)

    /// Cor de destaque da tela.
    var tint: LiveTint {
        switch self {
        case .home: return .gold
        case .biology: return .sky
        case .activity: return .coral
        case .stress(.great?): return .mint
        case .stress(.payAttention?): return .orange
        case .stress(.overload?): return .coral
        case .stress: return .sky
        }
    }

    /// Chão da tela: onde o cenário termina e os cards se apoiam.
    func groundHex(for mode: AppThemeMode) -> UInt32 {
        let themeGround: UInt32
        switch mode {
        case .light: return hues.paper
        case .megaDark: return hues.dark
        case .darkGray: return LiveScene.mix(hues.dark, 0x3A3C42, 0.5)
        case .eightBit: themeGround = 0x0C0E2A
        case .pitWall: themeGround = 0x060D14
        case .solarpunk: themeGround = 0x0A1B0E
        case .artDeco: themeGround = 0x140E05
        case .californiaSurf: themeGround = 0x2A0D12
        }
        // Os temas ilustrados mantêm o chão deles; fora da Home ele puxa um pouco para a cor da tela.
        return self == .home ? themeGround : LiveScene.mix(themeGround, hues.dark, 0.4)
    }

    private var hues: (dark: UInt32, paper: UInt32) {
        switch self {
        case .home: return (0x1C0F04, 0xFFF5E0)
        case .biology: return (0x0B0B26, 0xEEF1FF)
        case .activity: return (0x1F0A06, 0xFFEFE9)
        case .stress(.great?): return (0x04190F, 0xE7F8EF)
        case .stress(.payAttention?): return (0x1F1104, 0xFFF2E1)
        case .stress(.overload?): return (0x22060B, 0xFFEBEC)
        case .stress: return (0x071229, 0xE9F3FF)
        }
    }

    static func mix(_ a: UInt32, _ b: UInt32, _ amount: Double) -> UInt32 {
        let shifts: [UInt32] = [16, 8, 0]
        return shifts.reduce(0) { result, shift in
            let from = Double((a >> shift) & 0xFF)
            let to = Double((b >> shift) & 0xFF)
            return result | (UInt32((from + (to - from) * amount).rounded()) << shift)
        }
    }
}

extension ThemePalette {
    /// Tinta dos textos e ícones sobre blocos coloridos e balões, igual nos 8 temas.
    static let liveInkHex: UInt32 = 0x17120B

    var liveInk: Color { Self.hex(Self.liveInkHex) }
    var liveBubble: Color { Self.hex(0xFFFFFF) }
    var liveBubbleSecondary: Color { Self.hex(0x5B544B) }

    func liveFill(_ tint: LiveTint) -> Color { Self.hex(tint.fillHex(for: mode)) }
    func liveText(_ tint: LiveTint) -> Color { Self.hex(tint.inkHex(for: mode)) }

    /// O tema ativo com o chão, os cards e o destaque da tela pedida. Ícones, cenários e molduras seguem os do tema.
    func live(_ scene: LiveScene) -> ThemePalette {
        let ground = scene.groundHex(for: mode)
        let isLight = mode == .light
        let line = isLight ? liveInk : Color.white

        var copy = self
        copy.background = Self.hex(ground)
        copy.surface = Self.hex(liveSurfaceHex(ground))
        copy.surfaceElevated = Self.hex(isLight ? LiveScene.mix(ground, Self.liveInkHex, 0.06) : LiveScene.mix(ground, 0xFFFFFF, 0.15))
        copy.textSecondary = Self.hex(liveSecondaryTextHex(ground))
        copy.accent = liveText(scene.tint)
        copy.accentSoft = copy.accent.opacity(0.16)
        copy.onAccent = isLight ? .white : liveInk
        copy.ringTrack = line.opacity(isLight ? 0.12 : 0.18)
        copy.skeletonFill = line.opacity(0.10)
        if mode.isClassic {
            copy.textPrimary = isLight ? Self.hex(0x1B1712) : .white
            copy.border = line.opacity(0.12)
            copy.segmentedActivePillFill = copy.accent.opacity(0.28)
        }
        return copy
    }

    func liveSurfaceHex(_ ground: UInt32) -> UInt32 {
        mode == .light ? 0xFFFFFF : LiveScene.mix(ground, 0xFFFFFF, 0.075)
    }

    func liveSecondaryTextHex(_ ground: UInt32) -> UInt32 {
        mode == .light ? 0x5B544B : LiveScene.mix(ground, 0xFFFFFF, 0.76)
    }

    /// Véu do cenário: quase transparente na altura do rosto e sólido onde começam os cards.
    var liveVeil: Gradient {
        let stops: [(Double, Double)] = mode == .light
            ? [(0.62, 0), (0.20, 0.17), (0.16, 0.32), (0.86, 0.56), (1, 0.72)]
            : [(0.55, 0), (0.06, 0.17), (0.10, 0.34), (0.74, 0.58), (1, 0.76)]
        return Gradient(stops: stops.map { .init(color: background.opacity($0.0), location: $0.1) })
    }

    /// Fonte dos números e palavras de destaque: arredondada nos clássicos, serifada, mono ou pixel nos demais.
    func liveDisplayFont(_ size: CGFloat) -> Font {
        switch mode {
        case .light, .darkGray, .megaDark, .californiaSurf: return .system(size: size, weight: .heavy, design: .rounded)
        case .solarpunk, .artDeco: return .system(size: size, weight: .bold, design: .serif)
        case .pitWall: return .system(size: size * 0.92, weight: .bold, design: .monospaced)
        // Sem negrito: na Silkscreen-Bold o "4" vira um bloco cheio e 0, 6, 8 e 9 quase fecham.
        case .eightBit: return .custom(PixelFont.regularPostScriptName, fixedSize: size * 0.9)
        }
    }

    /// Valor de destaque. O "%" da Silkscreen parece um "Z": no 8-Bit ele vai na fonte arredondada.
    func liveValue(_ value: String, size: CGFloat) -> Text {
        guard isEightBit, value.hasSuffix("%") else { return Text(value) }
        let percent = Text(verbatim: "%").font(.system(size: size * 0.75, weight: .heavy, design: .rounded))
        return Text("\(Text(value.dropLast()))\(percent)")
    }
}

/// Onde fica a cabeça de cada treinador no desenho e na tela da Home (iPhone de 402 pt de largura).
/// As outras telas só aproximam ou afastam a partir daqui.
struct LiveCoachSpot {
    /// Centro da cabeça em fração da imagem.
    let head: UnitPoint
    let aspect: CGFloat
    let height: CGFloat
    let position: CGPoint

    static func forMode(_ mode: AppThemeMode) -> LiveCoachSpot {
        switch mode {
        case .light, .darkGray, .megaDark:
            return LiveCoachSpot(head: UnitPoint(x: 0.548, y: 0.16), aspect: 0.8, height: 607, position: CGPoint(x: 294, y: 72))
        case .eightBit:
            return LiveCoachSpot(head: UnitPoint(x: 0.45, y: 0.125), aspect: 413.0 / 857.0, height: 530, position: CGPoint(x: 272, y: 76))
        case .pitWall:
            return LiveCoachSpot(head: UnitPoint(x: 0.51, y: 0.14), aspect: 0.8, height: 653, position: CGPoint(x: 284, y: 78))
        case .solarpunk:
            return LiveCoachSpot(head: UnitPoint(x: 0.524, y: 0.13), aspect: 0.8, height: 625, position: CGPoint(x: 284, y: 80))
        case .artDeco:
            return LiveCoachSpot(head: UnitPoint(x: 0.54, y: 0.135), aspect: 0.8, height: 644, position: CGPoint(x: 281, y: 80))
        case .californiaSurf:
            return LiveCoachSpot(head: UnitPoint(x: 0.55, y: 0.19), aspect: 0.8, height: 512, position: CGPoint(x: 290, y: 100))
        }
    }
}

// MARK: - Níveis de Stress por extenso

extension StressMoodLevel {
    var liveWord: String {
        switch self {
        case .great: return "Ótimo"
        case .normal: return "Normal"
        case .payAttention: return "Atenção"
        case .overload: return "Sobrecarga"
        }
    }
}

extension ThemePalette {
    /// Nome próprio do nível nos temas que têm um ("FLORESCENDO", "YELLOW FLAG"); `nil` nos demais.
    func stressSignatureName(for mood: StressMoodLevel) -> String? {
        mode.isClassic || isEightBit ? nil : assetResolver.stressZoneShortTitle(for: mood)
    }

    func stressLevelName(for level: StressMatrixLevel) -> String {
        guard mode.isClassic || isEightBit else { return assetResolver.stressMatrixSubtitle(for: level) }
        switch level {
        case .low: return "Baixo"
        case .normal: return "Normal"
        case .high: return "Alto"
        }
    }
}
