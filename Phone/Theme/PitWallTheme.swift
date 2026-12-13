import SwiftUI

// MARK: - Forma Chanfrada a 45° (`ChamferedRectangle`)

/// Retângulo técnico com cantos chanfrados a 45°, compatível com `InsettableShape` e `.strokeBorder(...)`.
struct ChamferedRectangle: InsettableShape, Sendable {
    var cut: CGFloat = 10
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> ChamferedRectangle {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        guard r.width > 0, r.height > 0 else { return Path() }
        let c = min(cut, min(r.width, r.height) * 0.42)

        var path = Path()
        path.move(to: CGPoint(x: r.minX + c, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX - c, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.minY + c))
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - c))
        path.addLine(to: CGPoint(x: r.maxX - c, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX + c, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX, y: r.maxY - c))
        path.addLine(to: CGPoint(x: r.minX, y: r.minY + c))
        path.closeSubpath()
        return path
    }
}

// MARK: - Camada de Fundo e Moldura Técnica Pit Wall F1 (Regra Crítica: sombra estritamente no .background)

/// Desenha o card chanfrado Pit Wall F1 (`#141820`), borda técnica `1pt`, brilho/sombra estritamente na camada
/// de fundo (nunca sobre textos) e micro-miras `+` discretas nos cantos.
struct PitWallCardBackground: View {
    let surface: Color
    let borderColor: Color
    var tintOverlay: Color? = nil
    var cut: CGFloat = 10
    var borderLineWidth: CGFloat = 1.0
    var shadowColor: Color = Color(.sRGB, red: 0, green: 0, blue: 0, opacity: 0.42)
    var showCrosshairs: Bool = true
    var crosshairColor: Color = Color(.sRGB, red: 0, green: 0.90, blue: 1.0, opacity: 0.34)

    var body: some View {
        let shape = ChamferedRectangle(cut: cut)
        ZStack {
            // Sombra/glow restrito à camada de fundo da forma (jamais aplicada ao container com textos)
            shape
                .fill(surface)
                .shadow(color: shadowColor, radius: 10, x: 0, y: 4)

            if let tintOverlay {
                shape.fill(
                    LinearGradient(
                        colors: [tintOverlay, tintOverlay.opacity(0.0)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }

            shape.strokeBorder(borderColor, lineWidth: borderLineWidth)

            if showCrosshairs {
                PitWallCornerCrosshairs(cut: cut, color: crosshairColor)
            }
        }
        .allowsHitTesting(false)
    }
}

/// Micro-miras `+` discretas nos 4 cantos internos de um card de telemetria Pit Wall F1.
struct PitWallCornerCrosshairs: View {
    let cut: CGFloat
    let color: Color

    var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            guard size.width > 40, size.height > 32 else { return }
            let inset = max(7, cut * 0.72)
            let arm: CGFloat = 2.6
            let points = [
                CGPoint(x: inset, y: inset),
                CGPoint(x: size.width - inset, y: inset),
                CGPoint(x: inset, y: size.height - inset),
                CGPoint(x: size.width - inset, y: size.height - inset)
            ]

            var path = Path()
            for pt in points {
                path.move(to: CGPoint(x: pt.x - arm, y: pt.y))
                path.addLine(to: CGPoint(x: pt.x + arm, y: pt.y))
                path.move(to: CGPoint(x: pt.x, y: pt.y - arm))
                path.addLine(to: CGPoint(x: pt.x, y: pt.y + arm))
            }
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 0.9, lineCap: .square))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Textura de fundo Pit Wall F1 (`#0B0D11`): micro-grade milimetrada (`opacity 0.03`) + trama diagonal de fibra de carbono ultrafina.
struct PitWallCarbonGridBackground: View {
    var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            // 1. Micro-grade milimetrada técnica (passo 20pt, opacidade 0.03)
            var grid = Path()
            let step: CGFloat = 20
            var x: CGFloat = 0
            while x < size.width {
                grid.move(to: CGPoint(x: x, y: 0))
                grid.addLine(to: CGPoint(x: x, y: size.height))
                x += step
            }
            var y: CGFloat = 0
            while y < size.height {
                grid.move(to: CGPoint(x: 0, y: y))
                grid.addLine(to: CGPoint(x: size.width, y: y))
                y += step
            }
            context.stroke(grid, with: .color(Color.white.opacity(0.03)), lineWidth: 0.5)

            // 2. Fibra de carbono diagonal ultrafina (passo 10pt, opacidade 0.022)
            var carbon = Path()
            let diagStep: CGFloat = 10
            var offset: CGFloat = -size.height
            while offset < size.width + size.height {
                carbon.move(to: CGPoint(x: offset, y: 0))
                carbon.addLine(to: CGPoint(x: offset + size.height, y: size.height))
                offset += diagStep
            }
            context.stroke(carbon, with: .color(Color(.sRGB, red: 0.0, green: 0.90, blue: 1.0, opacity: 0.022)), lineWidth: 0.5)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Micro-tag de telemetria F1 (`ERS // CARGA`, `SYS.01 // VFC`, `BIO // DELTA`, `THM // STRESS`).
struct PitWallTelemetryTag: View {
    let text: String
    var accent: Color = Color(.sRGB, red: 0.0, green: 0.90, blue: 1.0, opacity: 1.0)

    var body: some View {
        HStack(spacing: 4) {
            Rectangle()
                .fill(accent)
                .frame(width: 4, height: 4)
            Text(text)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(accent.opacity(0.92))
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2.5)
        .background {
            ChamferedRectangle(cut: 3)
                .fill(accent.opacity(0.10))
                .overlay(
                    ChamferedRectangle(cut: 3)
                        .strokeBorder(accent.opacity(0.35), lineWidth: 0.75)
                )
        }
    }
}

// MARK: - 1. Home: Tacômetro Radial de Volante F1 (ticks a cada 10% + arco luminoso + micro-tag)

struct PitWallTachometerRingView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let progress: Double?
    let activeColor: Color
    let secondaryColor: Color
    let microTag: String
    let displayValue: String

    private let startDegrees: Double = 135.0
    private let sweepDegrees: Double = 270.0

    var body: some View {
        let clamped = progress.map { min(max($0, 0.0), 1.0) } ?? 0.0
        let hasValue = progress != nil

        ZStack {
            // 1. Fundo chanfrado escuro + sombra estritamente no fundo
            PitWallCardBackground(
                surface: theme.surface,
                borderColor: theme.border,
                tintOverlay: activeColor.opacity(0.08),
                cut: 10,
                borderLineWidth: 1.0,
                shadowColor: theme.cardShadow.color,
                showCrosshairs: true,
                crosshairColor: activeColor.opacity(0.32)
            )

            // 2. Escala radial de volante F1 (ticks a cada 10%, sub-ticks e arco luminoso)
            Canvas(rendersAsynchronously: false) { context, size in
                let side = min(size.width, size.height)
                let center = CGPoint(x: size.width / 2, y: size.height / 2 + 2)
                let outerR = side * 0.405
                let trackR = side * 0.345
                let tickCount = 20 // 20 intervalos = marcação principal a cada 10% (índice par)

                // Trilho escuro do arco
                var trackPath = Path()
                trackPath.addArc(
                    center: center,
                    radius: trackR,
                    startAngle: .degrees(startDegrees),
                    endAngle: .degrees(startDegrees + sweepDegrees),
                    clockwise: false
                )
                context.stroke(
                    trackPath,
                    with: .color(theme.ringTrack),
                    style: StrokeStyle(lineWidth: 5.5, lineCap: .butt)
                )

                // Arco luminoso preenchido
                if hasValue && clamped > 0 {
                    var activePath = Path()
                    activePath.addArc(
                        center: center,
                        radius: trackR,
                        startAngle: .degrees(startDegrees),
                        endAngle: .degrees(startDegrees + sweepDegrees * clamped),
                        clockwise: false
                    )
                    context.stroke(
                        activePath,
                        with: .color(activeColor.opacity(0.26)),
                        style: StrokeStyle(lineWidth: 9.5, lineCap: .butt)
                    )
                    context.stroke(
                        activePath,
                        with: .linearGradient(
                            Gradient(colors: [secondaryColor, activeColor]),
                            startPoint: CGPoint(x: center.x - trackR, y: center.y + trackR),
                            endPoint: CGPoint(x: center.x + trackR, y: center.y - trackR)
                        ),
                        style: StrokeStyle(lineWidth: 5.5, lineCap: .butt)
                    )
                }

                // Ticks radiais (a cada 10% com destaque maior)
                for idx in 0...tickCount {
                    let frac = Double(idx) / Double(tickCount)
                    let angle = (startDegrees + frac * sweepDegrees) * .pi / 180.0
                    let isMajor = (idx % 2 == 0)
                    let innerTickR = outerR - (isMajor ? 5.5 : 3.2)
                    var tick = Path()
                    tick.move(to: CGPoint(x: center.x + cos(angle) * innerTickR, y: center.y + sin(angle) * innerTickR))
                    tick.addLine(to: CGPoint(x: center.x + cos(angle) * outerR, y: center.y + sin(angle) * outerR))

                    let isLit = hasValue && frac <= clamped + 0.001
                    let color: Color = isLit
                        ? (frac >= 0.85 ? theme.metricCalories : activeColor)
                        : theme.textSecondary.opacity(isMajor ? 0.45 : 0.22)
                    context.stroke(tick, with: .color(color), lineWidth: isMajor ? 1.5 : 0.9)
                }
            }
            .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.84), value: clamped)

            // 3. Valor monoespaçado central + micro-tag inferior (`LOAD`, `ERS`, `SLEEP`)
            VStack(spacing: 1) {
                Text(displayValue)
                    .font(.system(size: 18, weight: .bold, design: .monospaced))
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .contentTransition(.numericText())

                Text(microTag)
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .tracking(0.9)
                    .foregroundStyle(activeColor)
                    .lineLimit(1)
            }
            .offset(y: 4)
        }
    }
}

// MARK: - 2. Home: Sensor Térmico de Pneu / Freio (Monitor de Saúde 2×3)

struct PitWallThermalSensorBarView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let normalizedPosition: Double?
    let tint: Color

    var body: some View {
        let width: CGFloat = 20
        let height: CGFloat = 76

        ZStack {
            // Corpo do sensor térmico com zona central verde ótima e pontas de alerta (âmbar/vermelho)
            VStack(spacing: 1.5) {
                // Topo: zona quente / alerta
                Rectangle()
                    .fill(theme.metricCalories.opacity(0.60))
                    .frame(height: 11)
                Rectangle()
                    .fill(theme.metricTime.opacity(0.50))
                    .frame(height: 8)
                // Centro: faixa operacional verde ótima (baseline pessoal)
                Rectangle()
                    .fill(theme.batteryHigh.opacity(0.78))
                    .frame(maxHeight: .infinity)
                    .overlay(
                        Rectangle()
                            .strokeBorder(theme.batteryHigh, lineWidth: 0.8)
                    )
                // Base: zona fria / atenção
                Rectangle()
                    .fill(theme.metricTime.opacity(0.50))
                    .frame(height: 8)
                Rectangle()
                    .fill(theme.accent.opacity(0.55))
                    .frame(height: 11)
            }
            .frame(width: 7, height: height - 4)
            .padding(.horizontal, 2)
            .background {
                ChamferedRectangle(cut: 3)
                    .fill(theme.background)
                    .overlay(
                        ChamferedRectangle(cut: 3)
                            .strokeBorder(theme.border, lineWidth: 0.9)
                    )
            }

            // Cursor horizontal fino de precisão na posição medida
            if let position = normalizedPosition {
                let clamped = min(max(position, 0.08), 0.92)
                let usable = height - 14
                let yPos = 7 + ((1.0 - clamped) * usable)

                HStack(spacing: 0) {
                    Rectangle()
                        .fill(tint)
                        .frame(width: 4, height: 4)
                        .rotationEffect(.degrees(45))
                    Rectangle()
                        .fill(theme.textPrimary)
                        .frame(width: 12, height: 2)
                    Rectangle()
                        .fill(tint)
                        .frame(width: 4, height: 4)
                        .rotationEffect(.degrees(45))
                }
                .position(x: width / 2, y: yPos)
                .animation(
                    reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.84),
                    value: clamped
                )
            }
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }
}

// MARK: - 3. Home / Stress / Biology: Barra de Progresso com Divisões de Setor

struct PitWallSectorProgressBarView: View {
    @Environment(\.vitalTheme) private var theme

    let progress: Double
    let tint: Color
    var sectors: Int = 3
    var height: CGFloat = 5
    var targetFraction: Double? = nil

    var body: some View {
        let clamped = min(max(progress, 0.0), 1.0)
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(theme.ringTrack)
                    .frame(height: height)

                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [tint.opacity(0.75), tint],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(clamped > 0 ? 4 : 0, w * clamped), height: height)

                // Divisões de setor (S1 | S2 | S3)
                ForEach(1..<max(2, sectors), id: \.self) { idx in
                    let xPos = w * (CGFloat(idx) / CGFloat(sectors))
                    Rectangle()
                        .fill(theme.background)
                        .frame(width: 2, height: height + 1)
                        .offset(x: xPos - 1)
                }

                if let targetFraction {
                    Rectangle()
                        .fill(theme.textPrimary)
                        .frame(width: 1.5, height: height + 4)
                        .offset(x: w * min(max(targetFraction, 0), 1) - 0.75)
                }
            }
            .frame(height: targetFraction != nil ? height + 4 : height)
        }
        .frame(height: targetFraction != nil ? height + 4 : height)
    }
}

// MARK: - 4. Biology: Arco Radial de Telemetria (`0.0 BASELINE`)

struct PitWallBiologyTelemetryArcView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let deltaYears: Double
    let formattedDelta: String
    let subtitleUppercase: String
    var arcDiameter: CGFloat = 236

    private let startDegrees: Double = 135.0
    private let sweepDegrees: Double = 270.0

    private var indicatorAngleFromTop: Double {
        let clamped = min(max(deltaYears, -10.0), 10.0)
        return (clamped / 10.0) * (sweepDegrees / 2.0)
    }

    var body: some View {
        let accent = theme.biologyAccentColor(for: deltaYears)
        let ringRadius = arcDiameter * 0.405

        ZStack {
            Canvas(rendersAsynchronously: false) { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2 + 8)
                let outerR = ringRadius + 14
                let innerR = ringRadius - 12

                // Trilho de fundo técnico
                var bgArc = Path()
                bgArc.addArc(
                    center: center,
                    radius: ringRadius,
                    startAngle: .degrees(startDegrees),
                    endAngle: .degrees(startDegrees + sweepDegrees),
                    clockwise: false
                )
                context.stroke(
                    bgArc,
                    with: .color(theme.ringTrack),
                    style: StrokeStyle(lineWidth: 12, lineCap: .butt)
                )

                // Arco de delta a partir do topo (270° = 0.0 BASELINE) até o ângulo atual
                let topDeg = 270.0
                let targetDeg = topDeg + indicatorAngleFromTop
                let sDeg = min(topDeg, targetDeg)
                let eDeg = max(topDeg, targetDeg)

                if abs(eDeg - sDeg) > 0.5 {
                    var deltaArc = Path()
                    deltaArc.addArc(
                        center: center,
                        radius: ringRadius,
                        startAngle: .degrees(sDeg),
                        endAngle: .degrees(eDeg),
                        clockwise: false
                    )
                    context.stroke(
                        deltaArc,
                        with: .color(accent.opacity(0.28)),
                        style: StrokeStyle(lineWidth: 18, lineCap: .butt)
                    )
                    context.stroke(
                        deltaArc,
                        with: .color(accent),
                        style: StrokeStyle(lineWidth: 12, lineCap: .butt)
                    )
                }

                // Escala radial de 40 ticks ao redor do arco (principais a cada 5 anos / 2.5 anos)
                let totalTicks = 40
                for idx in 0...totalTicks {
                    let frac = Double(idx) / Double(totalTicks)
                    let deg = startDegrees + frac * sweepDegrees
                    let rad = deg * .pi / 180.0
                    let isCenter = (idx == totalTicks / 2)
                    let isMajor = (idx % 4 == 0)
                    let tIn = isCenter ? (innerR - 4) : (isMajor ? outerR - 8 : outerR - 4.5)
                    let tOut = isCenter ? (outerR + 4) : outerR

                    var tick = Path()
                    tick.move(to: CGPoint(x: center.x + cos(rad) * tIn, y: center.y + sin(rad) * tIn))
                    tick.addLine(to: CGPoint(x: center.x + cos(rad) * tOut, y: center.y + sin(rad) * tOut))

                    let color: Color = isCenter
                        ? theme.textPrimary
                        : (isMajor ? theme.accent.opacity(0.65) : theme.textSecondary.opacity(0.32))
                    context.stroke(tick, with: .color(color), lineWidth: isCenter ? 2.0 : (isMajor ? 1.3 : 0.8))
                }
            }

            // Rótulo "0.0 BASELINE" no topo
            Text("0.0 BASELINE")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .tracking(1.0)
                .foregroundStyle(theme.textSecondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background {
                    ChamferedRectangle(cut: 3)
                        .fill(theme.surface)
                        .overlay(ChamferedRectangle(cut: 3).strokeBorder(theme.border, lineWidth: 0.75))
                }
                .offset(y: -(ringRadius + 24))

            // Marcador losango técnico na posição exata do delta
            Rectangle()
                .fill(theme.textPrimary)
                .frame(width: 11, height: 11)
                .overlay(Rectangle().strokeBorder(accent, lineWidth: 2))
                .rotationEffect(.degrees(45))
                .offset(y: -ringRadius)
                .rotationEffect(.degrees(indicatorAngleFromTop))
                .offset(y: 8)
                .animation(
                    reduceMotion ? nil : .spring(response: 0.48, dampingFraction: 0.82),
                    value: indicatorAngleFromTop
                )

            // Leitura central monoespaçada + tag BIO // DELTA
            VStack(spacing: 4) {
                PitWallTelemetryTag(text: "BIO // DELTA", accent: accent)

                Text(formattedDelta)
                    .font(.system(size: 52, weight: .bold, design: .monospaced))
                    .foregroundStyle(accent)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.74)
                    .contentTransition(.numericText())

                Text(subtitleUppercase)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundStyle(theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .offset(y: 12)
        }
        .frame(width: arcDiameter, height: arcDiameter + 18)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Diferença da Idade Biológica: \(formattedDelta) \(subtitleUppercase)")
    }
}

// MARK: - 5. Biology: Barra de Ritmo de Envelhecimento (Balanço Aerodinâmico)

struct PitWallAeroBalanceBarView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let normalizedPace: Double
    let paceColor: Color

    static func aeroStatusLabel(for pace: Double) -> String {
        if pace <= 0.85 { return "AERO OPTIMAL" }
        if pace <= 1.05 { return "AERO BALANCED" }
        if pace <= 1.35 { return "HIGH DRAG" }
        return "OVERLOAD DRAG"
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let clamped = min(max(normalizedPace, 0.0), 1.0)
            let cursorX = max(7, min(w - 7, w * clamped))

            ZStack(alignment: .leading) {
                // Escala aerodinâmica dividida em 4 setores térmicos
                HStack(spacing: 2) {
                    Rectangle().fill(theme.accent.opacity(0.75))
                    Rectangle().fill(theme.batteryHigh.opacity(0.80))
                    Rectangle().fill(theme.metricTime.opacity(0.75))
                    Rectangle().fill(theme.metricCalories.opacity(0.78))
                }
                .frame(height: 6)
                .overlay(
                    Rectangle()
                        .strokeBorder(theme.border, lineWidth: 0.75)
                )

                // Ticks verticais de balanço (0%, 25%, 50%, 75%, 100%)
                ForEach(0...4, id: \.self) { idx in
                    let isCenter = idx == 2
                    Rectangle()
                        .fill(isCenter ? theme.textPrimary : theme.textSecondary.opacity(0.55))
                        .frame(width: isCenter ? 2 : 1, height: isCenter ? 14 : 10)
                        .offset(x: (w * CGFloat(idx) / 4.0) - (isCenter ? 1 : 0.5))
                }

                // Cursor losango técnico
                Rectangle()
                    .fill(theme.textPrimary)
                    .frame(width: 10, height: 10)
                    .overlay(Rectangle().strokeBorder(paceColor, lineWidth: 2))
                    .rotationEffect(.degrees(45))
                    .offset(x: cursorX - 5)
                    .animation(
                        reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.84),
                        value: clamped
                    )
            }
            .frame(height: 16)
        }
        .frame(height: 16)
    }
}

// MARK: - 6. Activity: Balão TEAM RADIO // RACE ENGINEER

struct PitWallTeamRadioBubbleShape: Shape {
    var cut: CGFloat = 10
    var tailFraction: Double = 0.30
    var tailHeight: CGFloat = 12
    var tailWidth: CGFloat = 18

    func path(in rect: CGRect) -> Path {
        let bodyMaxY = rect.maxY - tailHeight
        let c = min(cut, min(rect.width, bodyMaxY) * 0.25)
        let clampedTailCenter = min(
            max(rect.minX + rect.width * CGFloat(tailFraction), rect.minX + c + tailWidth),
            rect.maxX - c - tailWidth
        )
        let tailLeft = clampedTailCenter - tailWidth * 0.45
        let tailRight = clampedTailCenter + tailWidth * 0.55
        let tailTipX = clampedTailCenter - tailWidth * 0.15

        var path = Path()
        path.move(to: CGPoint(x: rect.minX + c, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - c, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + c))
        path.addLine(to: CGPoint(x: rect.maxX, y: bodyMaxY - c))
        path.addLine(to: CGPoint(x: rect.maxX - c, y: bodyMaxY))
        // Cauda apontando para o Engenheiro de Pista
        path.addLine(to: CGPoint(x: tailRight, y: bodyMaxY))
        path.addLine(to: CGPoint(x: tailTipX, y: rect.maxY))
        path.addLine(to: CGPoint(x: tailLeft, y: bodyMaxY))
        path.addLine(to: CGPoint(x: rect.minX + c, y: bodyMaxY))
        path.addLine(to: CGPoint(x: rect.minX, y: bodyMaxY - c))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + c))
        path.closeSubpath()
        return path
    }
}

/// Balão de comunicação `TEAM RADIO // RACE ENGINEER` com moldura chanfrada escura,
/// faixa lateral vermelha `#FF4D2E` e linhas técnicas ciano `#00E5FF`.
struct PitWallTeamRadioBubbleView<Content: View>: View {
    @Environment(\.vitalTheme) private var theme

    var tailFraction: Double = 0.30
    @ViewBuilder var content: () -> Content

    static func tailTipOffset(width: CGFloat, tailFraction: Double = 0.30) -> CGFloat {
        let cut: CGFloat = 10
        let tailWidth: CGFloat = 18
        let center = min(max(width * CGFloat(tailFraction), cut + tailWidth), width - cut - tailWidth)
        return center - tailWidth * 0.15
    }

    var body: some View {
        let shape = PitWallTeamRadioBubbleShape(cut: 10, tailFraction: tailFraction)
        let racingRed = Color(.sRGB, red: 1.0, green: 0x4D / 255.0, blue: 0x2E / 255.0, opacity: 1.0)
        let electricCyan = Color(.sRGB, red: 0.0, green: 0xE5 / 255.0, blue: 1.0, opacity: 1.0)

        HStack(alignment: .top, spacing: 10) {
            // Barra lateral vermelha de rádio F1 (#FF4D2E)
            Rectangle()
                .fill(racingRed)
                .frame(width: 3.5)
                .padding(.vertical, 2)

            content()
        }
        .padding(.leading, 12)
        .padding(.trailing, 14)
        .padding(.top, 12)
        .padding(.bottom, 24)
        .background {
            ZStack {
                shape
                    .fill(Color(.sRGB, red: 0x10 / 255.0, green: 0x15 / 255.0, blue: 0x1F / 255.0, opacity: 0.96))
                    .shadow(color: Color.black.opacity(0.50), radius: 12, x: 0, y: 5)

                // Brilho ciano sutil no topo do visor de rádio
                shape
                    .fill(
                        LinearGradient(
                            colors: [electricCyan.opacity(0.10), Color.clear],
                            startPoint: .topLeading,
                            endPoint: .center
                        )
                    )

                shape
                    .stroke(electricCyan.opacity(0.55), lineWidth: 1.1)
            }
            .allowsHitTesting(false)
        }
    }
}
