import SwiftUI

// MARK: - Grade do balão 8-bits (lógica pura, testável)

/// Tipo de cada célula do balão pixelado, na paleta do asset de referência.
enum PixelBubbleCell: UInt8, Sendable {
    case empty
    case outline   // borda externa preta
    case navy      // borda interna azul-marinho (topo, esquerda, cauda e cantos)
    case red       // detalhe vermelho (direita e base)
    case fill      // interior claro
}

/// Monta, célula a célula, um balão de RPG com cantos em degraus e cauda inferior esquerda.
/// O corpo cresce com o texto sem nunca deformar cantos ou cauda (nada é esticado).
struct PixelSpeechBubbleGrid: Equatable, Sendable {
    static let cornerSteps = 3

    let columns: Int
    let bodyRows: Int
    let tailRows: Int
    let tailStart: Int
    let tailWidth: Int
    let cells: [[PixelBubbleCell]]

    var rows: Int { bodyRows + tailRows }

    /// Coluna da ponta da cauda (onde ela aponta para o Coach).
    var tailTipColumn: Int { tailStart + 1 }

    init(columns rawColumns: Int, bodyRows rawBodyRows: Int, tailRows: Int = 7, tailWidth: Int = 8, tailFraction: Double = 0.3) {
        let columns = max(rawColumns, 16)
        let bodyRows = max(rawBodyRows, 10)
        let tailRows = max(tailRows, 2)
        let tailWidth = max(tailWidth, tailRows + 1)
        let maxStart = max(columns - tailWidth - Self.cornerSteps - 2, Self.cornerSteps + 2)
        let start = min(max(Int((Double(columns) * tailFraction).rounded()) - 1, Self.cornerSteps + 2), maxStart)

        self.columns = columns
        self.bodyRows = bodyRows
        self.tailRows = tailRows
        self.tailStart = start
        self.tailWidth = tailWidth
        self.cells = Self.build(columns: columns, bodyRows: bodyRows, tailRows: tailRows, tailStart: start, tailWidth: tailWidth)
    }

    func cell(column: Int, row: Int) -> PixelBubbleCell {
        guard row >= 0, row < rows, column >= 0, column < columns else { return .empty }
        return cells[row][column]
    }

    private static func build(columns: Int, bodyRows: Int, tailRows: Int, tailStart: Int, tailWidth: Int) -> [[PixelBubbleCell]] {
        let rows = bodyRows + tailRows

        func isInside(_ c: Int, _ r: Int) -> Bool {
            guard c >= 0, c < columns, r >= 0, r < rows else { return false }
            if r < bodyRows {
                let dx = min(c, columns - 1 - c)
                let dy = min(r, bodyRows - 1 - r)
                return dx + dy >= cornerSteps
            }
            let t = r - bodyRows
            return c >= tailStart && c < tailStart + tailWidth - t
        }

        let neighbors4 = [(1, 0), (-1, 0), (0, 1), (0, -1)]

        var grid = Array(repeating: Array(repeating: PixelBubbleCell.empty, count: columns), count: rows)
        for r in 0..<rows {
            for c in 0..<columns where isInside(c, r) {
                let touchesOutside = neighbors4.contains { !isInside(c + $0.0, r + $0.1) }
                grid[r][c] = touchesOutside ? .outline : .fill
            }
        }

        func isTailZone(_ c: Int, _ r: Int) -> Bool {
            r >= bodyRows - 3 && c >= tailStart && c < tailStart + tailWidth
        }

        // Faixa interna: vermelho à direita e na base; azul-marinho no topo, esquerda e cauda.
        var rim = grid
        for r in 0..<rows {
            for c in 0..<columns where grid[r][c] == .fill {
                let outlineRight = grid[r][min(c + 1, columns - 1)] == .outline
                let outlineBelow = r + 1 < rows && grid[r + 1][c] == .outline
                let outlineLeft = c > 0 && grid[r][c - 1] == .outline
                let outlineAbove = r > 0 && grid[r - 1][c] == .outline
                guard outlineRight || outlineBelow || outlineLeft || outlineAbove else { continue }
                if isTailZone(c, r) {
                    rim[r][c] = .navy
                } else {
                    rim[r][c] = (outlineRight || outlineBelow) ? .red : .navy
                }
            }
        }

        // Segunda camada: sombra azul-marinho acima do vermelho da base e cantos internos suavizados.
        var result = rim
        for r in 0..<rows {
            for c in 0..<columns where rim[r][c] == .fill {
                let rimNeighbors = neighbors4.filter { offset in
                    let nc = c + offset.0
                    let nr = r + offset.1
                    guard nc >= 0, nc < columns, nr >= 0, nr < rows else { return false }
                    return rim[nr][nc] == .navy || rim[nr][nc] == .red
                }.count
                let isBottomShadowRow = r == bodyRows - 3 && !isTailZone(c, r)
                    && rim[r + 1][c] == .red
                if rimNeighbors >= 2 || isBottomShadowRow {
                    result[r][c] = .navy
                }
            }
        }
        return result
    }
}

// MARK: - Balão de Fala Pixelado Expansível

/// Balão 8-bits desenhado em `Canvas` (grade de `cell` pt). Cresce com o conteúdo sem distorcer cantos nem cauda.
struct PixelSpeechBubbleView<Content: View>: View {
    @Environment(\.vitalTheme) private var theme

    var cell: CGFloat = 3
    var tailRows: Int = 7
    var tailWidth: Int = 8
    var tailFraction: Double = 0.3
    @ViewBuilder var content: () -> Content

    /// Distância horizontal (pt) do início do balão até a ponta da cauda, para alinhar o Coach.
    static func tailTipOffset(width: CGFloat, cell: CGFloat = 3, tailFraction: Double = 0.3) -> CGFloat {
        let columns = Int(width / cell)
        let grid = PixelSpeechBubbleGrid(columns: columns, bodyRows: 10, tailFraction: tailFraction)
        let originX = ((width - CGFloat(grid.columns) * cell) / 2).rounded(.down)
        return originX + (CGFloat(grid.tailTipColumn) + 0.5) * cell
    }

    var body: some View {
        content()
            .padding(.horizontal, cell * 6)
            .padding(.top, cell * 5)
            .padding(.bottom, cell * 6)
            .padding(.bottom, CGFloat(tailRows) * cell)
            .background {
                Canvas(rendersAsynchronously: false) { context, size in
                    let columns = Int(size.width / cell)
                    let bodyRows = Int((size.height - CGFloat(tailRows) * cell) / cell)
                    let grid = PixelSpeechBubbleGrid(
                        columns: columns,
                        bodyRows: bodyRows,
                        tailRows: tailRows,
                        tailWidth: tailWidth,
                        tailFraction: tailFraction
                    )
                    let originX = ((size.width - CGFloat(grid.columns) * cell) / 2).rounded(.down)
                    let originY = (size.height - CGFloat(grid.rows) * cell).rounded(.down)

                    var outline = Path()
                    var navy = Path()
                    var red = Path()
                    var fill = Path()
                    for r in 0..<grid.rows {
                        for c in 0..<grid.columns {
                            let kind = grid.cells[r][c]
                            guard kind != .empty else { continue }
                            // Origem em pt inteiro + célula de 3pt: bordas caem exatamente no grid de pixels.
                            let rect = CGRect(
                                x: originX + CGFloat(c) * cell,
                                y: originY + CGFloat(r) * cell,
                                width: cell,
                                height: cell
                            )
                            switch kind {
                            case .outline: outline.addRect(rect)
                            case .navy: navy.addRect(rect)
                            case .red: red.addRect(rect)
                            case .fill: fill.addRect(rect)
                            case .empty: break
                            }
                        }
                    }
                    context.fill(fill, with: .color(theme.coachBubbleFill))
                    context.fill(navy, with: .color(theme.coachBubbleNavy))
                    context.fill(red, with: .color(theme.coachBubbleRed))
                    context.fill(outline, with: .color(theme.coachBubbleOutline))
                }
                .allowsHitTesting(false)
            }
    }
}
