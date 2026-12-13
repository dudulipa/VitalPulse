import Charts
import SwiftUI

/// Aba `Biology` editorial premium (inspirada em WHOOP Healthspan, Bevel Longevity e Apple Health):
/// - Atmosfera limpa sem caixa pesada no Hero, com brilho ambiente semântico dissolvendo no fundo dos 3 temas
/// - Seletor superior duplo em cápsulas translúcidas (`Visão Geral` | `Idade Biológica`) com borda especular
/// - Hero Gauge escultórico (`28pt`, `242pt`, `270°`) com bolinha matematicamente cravada no centro do traço
/// - Comparativo 2 colunas, velocímetro visual de Ritmo de Envelhecimento (`Pace of Aging`) e card PhenoAge
/// - Cards elevados suaves de fatores com micro-barra de progresso rumo à meta saudável de longevidade
struct BiologyView: View {
    @Bindable var appState: AppState
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isMethodologySheetPresented: Bool = false
    @State private var isPhenoAgeSheetPresented: Bool = false
    @State private var expandedDriverID: String?

    var body: some View {
        let result = appState.buildBiologicalAgeResult()
        let ambientColor = theme.biologyTopAmbientColor(for: result.deltaYears)

        ZStack(alignment: .top) {
            VitalScreenBackground()

            editorialTopAtmosphere(color: ambientColor)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: theme.isEightBit ? Theme.Spacing.sm : Theme.Spacing.lg) {
                        topHeaderRow
                        dualGlassSectionSelector(result: result)

                        if appState.selectedBiologySection == .biologicalAge {
                            biologicalAgeEditorialHero(result: result)
                                .transition(.opacity)

                            driverSections(result: result)
                                .id("biology_drivers")
                                .transition(.opacity)
                        } else {
                            overviewSection(result: result)
                                .transition(.opacity)
                        }

                        Text(result.wellnessDisclaimer)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary.opacity(0.80))
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, Theme.Spacing.xxs)
                    }
                    .padding(.horizontal, Theme.Spacing.md)
                    .padding(.top, Theme.Spacing.xs)
                    .padding(.bottom, Theme.Sizes.nativeTabScrollBottomPadding)
                }
                .refreshable {
                    await appState.refreshCurrentTab()
                }
                .onAppear {
                    scrollToDriversIfNeeded(proxy: proxy)
                }
                .onChange(of: appState.historyBaselineSamples.count) { _, _ in
                    scrollToDriversIfNeeded(proxy: proxy)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: appState.selectedBiologySection)
        .task {
            await appState.ensureHistoryLoaded(days: 180)
        }
        .sheet(isPresented: $isMethodologySheetPresented) {
            methodologySheet(result: result)
        }
        .sheet(isPresented: $isPhenoAgeSheetPresented) {
            PhenoAgeCalibrationSheetView(
                appState: appState,
                chronologicalAgeYears: result.chronologicalAgeYears
            )
            .environment(\.vitalTheme, appState.themePalette)
            .preferredColorScheme(appState.selectedTheme.preferredColorScheme)
        }
    }

    // MARK: - A. Atmosfera Editorial de Topo

    private func editorialTopAtmosphere(color: Color) -> some View {
        let topRadialOpacity: Double = switch theme.mode {
        case .light: 0.16
        case .darkGray: 0.22
        case .megaDark: 0.26
        case .eightBit: 0.12
        case .pitWall: 0.16
        case .solarpunk: 0.18
        case .artDeco: 0.17
        case .californiaSurf: 0.17
        }
        let midRadialOpacity: Double = switch theme.mode {
        case .light: 0.06
        case .darkGray: 0.09
        case .megaDark: 0.11
        case .eightBit: 0.04
        case .pitWall: 0.06
        case .solarpunk: 0.08
        case .artDeco: 0.075
        case .californiaSurf: 0.075
        }
        let linearTopOpacity: Double = switch theme.mode {
        case .light: 0.10
        case .darkGray: 0.14
        case .megaDark: 0.16
        case .eightBit: 0.08
        case .pitWall: 0.10
        case .solarpunk: 0.12
        case .artDeco: 0.11
        case .californiaSurf: 0.11
        }

        return ZStack(alignment: .top) {
            LinearGradient(
                stops: [
                    .init(color: color.opacity(linearTopOpacity), location: 0.0),
                    .init(color: color.opacity(linearTopOpacity * 0.35), location: 0.38),
                    .init(color: theme.background.opacity(0.0), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 440)

            RadialGradient(
                stops: [
                    .init(color: color.opacity(topRadialOpacity), location: 0.0),
                    .init(color: color.opacity(midRadialOpacity), location: 0.45),
                    .init(color: color.opacity(0.0), location: 1.0)
                ],
                center: UnitPoint(x: 0.5, y: 0.34),
                startRadius: 12,
                endRadius: 310
            )
            .frame(height: 480)
        }
    }

    // MARK: - Top Header

    private var topHeaderRow: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: Theme.Spacing.xs) {
                    Text("Biology")
                        .vitalFont(.screenTitle)
                        .tracking(theme.isEightBit ? 0 : -0.5)
                        .foregroundStyle(theme.textPrimary)

                    if appState.isLoadingHistory {
                        if theme.isEightBit {
                            PixelSpriteView(.stateLoading, size: 22)
                        } else {
                            ProgressView()
                                .tint(theme.accent)
                                .scaleEffect(0.82)
                        }
                    }
                }
                Text("Longevidade, hábitos e condicionamento")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
            }

            Spacer(minLength: Theme.Spacing.xs)

            Button {
                appState.isProfileSheetPresented = true
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                        .fill(theme.surfaceElevated.opacity(theme.mode == .light ? 0.85 : (theme.isEightBit ? 1.0 : 0.72)))
                    if let initials = appState.localProfile.initials {
                        Text(initials)
                            .vitalFont(.badge)
                            .foregroundStyle(theme.textPrimary)
                    } else {
                        Image(systemName: "person.fill")
                            .font(Theme.Typography.subheadline.weight(.semibold))
                            .foregroundStyle(theme.textPrimary)
                    }
                }
                .frame(width: 38, height: 38)
                .vitalGlassCircle(interactive: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Perfil e configurações de Biologia")
        }
    }

    // MARK: - B. Seletor Superior Duplo em Cápsulas Translúcidas (`Visão Geral` | `Idade Biológica`)

    private func dualGlassSectionSelector(result: BiologicalAgeResult) -> some View {
        let isOverview = appState.selectedBiologySection == .overview
        let isBioAge = appState.selectedBiologySection == .biologicalAge
        let bioAccent = theme.biologyAccentColor(for: result.deltaYears)
        let selectorShape = RoundedRectangle(cornerRadius: VitalTheme.Radii.adaptive(20, for: theme.mode), style: .continuous)

        return HStack(spacing: Theme.Spacing.sm) {
            // Cápsula Esquerda: Visão Geral
            Button {
                appState.playEightBitSound(.tap)
                withAnimation(theme.standardAnimation(reduceMotion: reduceMotion)) {
                    appState.selectedBiologySection = .overview
                }
            } label: {
                HStack(spacing: 10) {
                    if theme.isEightBit {
                        PixelSpriteView(.iconDNA, size: 26)
                            .frame(width: 34, height: 34)
                    } else if theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf {
                        ThemedIcon(sfSymbol: "camera.macro", pixelAsset: .iconDNA, size: 26)
                            .frame(width: 34, height: 34)
                    } else {
                        multicolorLongevityIcon
                            .frame(width: 34, height: 34)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Visão Geral")
                            .vitalFont(.microBold)
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(1)
                        Text(result.overviewCapsuleSummary)
                            .vitalFont(.microLabel)
                            .foregroundStyle(theme.statusGood)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background {
                    if theme.isEightBit {
                        PixelHardShadowBoxBackground(
                            surface: isOverview ? theme.surfaceElevated : theme.surface,
                            shadowColor: isOverview ? theme.cardShadow.color : theme.pixelOuterBorder.opacity(0.65)
                        )
                    } else if theme.isPitWall {
                        PitWallCardBackground(
                            surface: isOverview ? theme.surfaceElevated : theme.surface,
                            borderColor: isOverview ? theme.statusGood.opacity(0.75) : theme.border,
                            tintOverlay: isOverview ? theme.statusGood.opacity(0.10) : nil,
                            cut: 9,
                            borderLineWidth: isOverview ? 1.2 : 1.0,
                            shadowColor: theme.cardShadow.color,
                            showCrosshairs: false
                        )
                    } else if theme.isSolarpunk {
                        SolarpunkCardBackground(
                            surface: isOverview ? theme.surfaceElevated : theme.surface,
                            borderColor: isOverview ? theme.statusGood.opacity(0.75) : theme.solarpunkBrass.opacity(0.55),
                            tintOverlay: isOverview ? theme.statusGood.opacity(0.10) : nil,
                            cornerRadius: 18,
                            borderLineWidth: isOverview ? 1.3 : 1.1,
                            shadowColor: theme.cardShadow.color,
                            showCornerOrnaments: false
                        )
                    } else if theme.isArtDeco {
                        ArtDecoCardBackground(
                            surface: isOverview ? theme.surfaceElevated : theme.surface,
                            borderColor: isOverview ? theme.artDecoGold : theme.artDecoGold.opacity(0.48),
                            tintOverlay: isOverview ? theme.artDecoGold.opacity(0.10) : nil,
                            step: 6,
                            borderLineWidth: isOverview ? 1.2 : 0.9,
                            shadowColor: theme.cardShadow.color,
                            showTopDiamond: isOverview
                        )
                    } else if theme.isCaliforniaSurf {
                        CaliforniaSurfCardBackground(
                            surface: isOverview ? theme.surfaceElevated : theme.surface,
                            borderColor: isOverview ? theme.statusGood.opacity(0.80) : theme.border,
                            tintOverlay: isOverview ? theme.statusGood.opacity(0.10) : nil,
                            cornerRadius: 18,
                            shadowColor: theme.cardShadow.color,
                            showStripes: isOverview
                        )
                    } else {
                        selectorShape
                            .fill(selectorCapsuleFill(isSelected: isOverview, accent: theme.statusGood))
                            .shadow(
                                color: isOverview ? theme.cardShadow.color : .clear,
                                radius: isOverview ? 10 : 0,
                                x: 0,
                                y: isOverview ? 4 : 0
                            )
                    }
                }
                .overlay {
                    if theme.isEightBit {
                        Rectangle()
                            .inset(by: 2)
                            .strokeBorder(isOverview ? theme.statusGood : theme.pixelInnerHighlight, lineWidth: 1.5)
                            .allowsHitTesting(false)
                        Rectangle()
                            .strokeBorder(theme.pixelOuterBorder, lineWidth: 2)
                            .allowsHitTesting(false)
                    } else if !theme.isPitWall && !theme.isSolarpunk && !theme.isArtDeco && !theme.isCaliforniaSurf {
                        selectorShape
                            .strokeBorder(
                                specularBorderGradient(isSelected: isOverview, accent: theme.statusGood),
                                lineWidth: isOverview ? 1.25 : 0.75
                            )
                    }
                }
                .contentShape(selectorShape)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isOverview ? .isSelected : [])

            // Cápsula Direita: Idade Biológica
            Button {
                appState.playEightBitSound(.tap)
                withAnimation(theme.standardAnimation(reduceMotion: reduceMotion)) {
                    appState.selectedBiologySection = .biologicalAge
                }
            } label: {
                HStack(spacing: 10) {
                    if theme.isEightBit {
                        PixelSpriteView(.iconHourglass, size: 26)
                            .frame(width: 34, height: 34)
                    } else if theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf {
                        ThemedIcon(sfSymbol: "speedometer", pixelAsset: .iconTimer, size: 26)
                            .frame(width: 34, height: 34)
                    } else {
                        ZStack {
                            Circle()
                                .fill(bioAccent.opacity(theme.mode == .light ? 0.14 : 0.20))
                            miniSculpturalArcIcon(deltaYears: result.deltaYears)
                                .frame(width: 19, height: 19)
                        }
                        .frame(width: 34, height: 34)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Idade Biológica")
                            .vitalFont(.microBold)
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                        Text(result.capsuleDeltaText)
                            .vitalFont(.microLabel)
                            .foregroundStyle(bioAccent)
                            .monospacedDigit()
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background {
                    if theme.isEightBit {
                        PixelHardShadowBoxBackground(
                            surface: isBioAge ? theme.surfaceElevated : theme.surface,
                            shadowColor: isBioAge ? theme.cardShadow.color : theme.pixelOuterBorder.opacity(0.65)
                        )
                    } else if theme.isPitWall {
                        PitWallCardBackground(
                            surface: isBioAge ? theme.surfaceElevated : theme.surface,
                            borderColor: isBioAge ? bioAccent.opacity(0.78) : theme.border,
                            tintOverlay: isBioAge ? bioAccent.opacity(0.10) : nil,
                            cut: 9,
                            borderLineWidth: isBioAge ? 1.2 : 1.0,
                            shadowColor: theme.cardShadow.color,
                            showCrosshairs: false
                        )
                    } else if theme.isSolarpunk {
                        SolarpunkCardBackground(
                            surface: isBioAge ? theme.surfaceElevated : theme.surface,
                            borderColor: isBioAge ? bioAccent.opacity(0.80) : theme.solarpunkBrass.opacity(0.55),
                            tintOverlay: isBioAge ? bioAccent.opacity(0.10) : nil,
                            cornerRadius: 18,
                            borderLineWidth: isBioAge ? 1.3 : 1.1,
                            shadowColor: theme.cardShadow.color,
                            showCornerOrnaments: false
                        )
                    } else if theme.isArtDeco {
                        ArtDecoCardBackground(
                            surface: isBioAge ? theme.surfaceElevated : theme.surface,
                            borderColor: isBioAge ? theme.artDecoGold : theme.artDecoGold.opacity(0.48),
                            tintOverlay: isBioAge ? theme.artDecoGold.opacity(0.10) : nil,
                            step: 6,
                            borderLineWidth: isBioAge ? 1.2 : 0.9,
                            shadowColor: theme.cardShadow.color,
                            showTopDiamond: isBioAge
                        )
                    } else if theme.isCaliforniaSurf {
                        CaliforniaSurfCardBackground(
                            surface: isBioAge ? theme.surfaceElevated : theme.surface,
                            borderColor: isBioAge ? bioAccent.opacity(0.80) : theme.border,
                            tintOverlay: isBioAge ? bioAccent.opacity(0.10) : nil,
                            cornerRadius: 18,
                            shadowColor: theme.cardShadow.color,
                            showStripes: isBioAge
                        )
                    } else {
                        selectorShape
                            .fill(selectorCapsuleFill(isSelected: isBioAge, accent: bioAccent))
                            .shadow(
                                color: isBioAge ? theme.cardShadow.color : .clear,
                                radius: isBioAge ? 10 : 0,
                                x: 0,
                                y: isBioAge ? 4 : 0
                            )
                    }
                }
                .overlay {
                    if theme.isEightBit {
                        Rectangle()
                            .inset(by: 2)
                            .strokeBorder(isBioAge ? bioAccent : theme.pixelInnerHighlight, lineWidth: 1.5)
                            .allowsHitTesting(false)
                        Rectangle()
                            .strokeBorder(theme.pixelOuterBorder, lineWidth: 2)
                            .allowsHitTesting(false)
                    } else if !theme.isPitWall && !theme.isSolarpunk && !theme.isArtDeco && !theme.isCaliforniaSurf {
                        selectorShape
                            .strokeBorder(
                                specularBorderGradient(isSelected: isBioAge, accent: bioAccent),
                                lineWidth: isBioAge ? 1.25 : 0.75
                            )
                    }
                }
                .contentShape(selectorShape)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isBioAge ? .isSelected : [])
        }
    }

    private func selectorCapsuleFill(isSelected: Bool, accent: Color) -> LinearGradient {
        switch theme.mode {
        case .light:
            let top = isSelected ? Color.white.opacity(0.95) : Color.white.opacity(0.62)
            let bottom = isSelected ? accent.opacity(0.06) : Color.white.opacity(0.45)
            return LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .darkGray:
            let top = isSelected ? theme.surface.opacity(0.96) : theme.surface.opacity(0.54)
            let bottom = isSelected ? theme.surfaceElevated.opacity(0.82) : theme.surface.opacity(0.38)
            return LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .megaDark:
            let top = isSelected ? theme.surfaceElevated.opacity(0.92) : theme.surface.opacity(0.55)
            let bottom = isSelected ? theme.surface.opacity(0.88) : theme.surface.opacity(0.36)
            return LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .eightBit, .pitWall, .solarpunk, .artDeco, .californiaSurf:
            let fill = isSelected ? theme.surfaceElevated : theme.surface
            return LinearGradient(colors: [fill, fill], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    private func specularBorderGradient(isSelected: Bool, accent: Color) -> LinearGradient {
        let topLeadingColor: Color
        if isSelected {
            topLeadingColor = theme.mode == .light
                ? accent.opacity(0.45)
                : Color.white.opacity(0.30)
        } else {
            topLeadingColor = theme.mode == .light
                ? Color.white.opacity(0.85)
                : Color.white.opacity(0.16)
        }

        let midColor = isSelected ? accent.opacity(theme.mode == .light ? 0.22 : 0.36) : Color.white.opacity(0.04)

        return LinearGradient(
            stops: [
                .init(color: topLeadingColor, location: 0.0),
                .init(color: midColor, location: 0.48),
                .init(color: Color.clear, location: 1.0)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var multicolorLongevityIcon: some View {
        ZStack {
            Circle()
                .fill(theme.surfaceElevated.opacity(theme.mode == .light ? 0.95 : 0.72))
            Circle()
                .stroke(
                    AngularGradient(
                        colors: [
                            theme.biologyYoungEnd,
                            theme.biologyYoungStart,
                            theme.statusGood,
                            theme.strainStart,
                            theme.biologyYoungEnd
                        ],
                        center: .center
                    ),
                    lineWidth: 2.5
                )
                .padding(3)
            Image(systemName: "camera.macro")
                .symbolRenderingMode(.hierarchical)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.biologyYoungStart)
        }
    }

    private func miniSculpturalArcIcon(deltaYears: Double) -> some View {
        Circle()
            .trim(from: 0, to: 0.75)
            .stroke(
                theme.biologySculpturalArcGradient(for: deltaYears),
                style: StrokeStyle(lineWidth: 2.8, lineCap: .round)
            )
            .rotationEffect(.degrees(135))
    }

    // MARK: - C & D. Hero Editorial Sem Caixa Pesada + Comparativo + Velocímetro + PhenoAge

    private func biologicalAgeEditorialHero(result: BiologicalAgeResult) -> some View {
        let accent = theme.biologyAccentColor(for: result.deltaYears)

        return VStack(spacing: theme.isEightBit ? 12 : Theme.Spacing.lg) {
            // C. Hero Gauge Escultórico flutuando diretamente sobre o canvas editorial
            ZStack(alignment: .topTrailing) {
                BiologicalAgeHeroArcView(
                    deltaYears: result.deltaYears,
                    formattedDelta: result.formattedSignedDelta,
                    subtitleUppercase: result.deltaSubtitleUppercase
                )
                .frame(maxWidth: .infinity)
                .padding(.top, theme.isEightBit ? 0 : Theme.Spacing.xs)

                // Botão (i) discreto no canto superior direito da área do gauge
                Button {
                    isMethodologySheetPresented = true
                } label: {
                    Image(systemName: "info.circle")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(theme.textSecondary)
                        .frame(width: 34, height: 34)
                        .background(
                            theme.surface.opacity(theme.mode == .light ? 0.78 : (theme.isEightBit ? 1.0 : 0.56)),
                            in: RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                        )
                        .overlay {
                            if theme.isEightBit {
                                Rectangle()
                                    .strokeBorder(theme.pixelInnerHighlight, lineWidth: 1.5)
                            } else {
                                Circle()
                                    .strokeBorder(
                                        specularBorderGradient(isSelected: false, accent: accent),
                                        lineWidth: 0.75
                                    )
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Metodologia científica e aviso de bem-estar")
            }

            // D1. Tipografia Editorial Forte (sem moldura pesada)
            VStack(spacing: theme.isEightBit ? 4 : Theme.Spacing.xs) {
                Text(result.headline)
                    .vitalFont(.sectionTitle)
                    .tracking(theme.isEightBit ? 0 : -0.35)
                    .foregroundStyle(theme.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Text(result.narrative)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(theme.isEightBit ? 2.0 : 3.5)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Theme.Spacing.xs)
            }

            // D2. Bloco Comparativo Limpo de 2 Colunas separado por divisor ultrafino
            VStack(spacing: theme.isEightBit ? 10 : Theme.Spacing.md) {
                hairlineSeparator

                HStack(alignment: .center, spacing: 0) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Idade Biológica")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)

                        Text(result.formattedBiologicalAge)
                            .vitalFont(.metricValue)
                            .foregroundStyle(accent)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Rectangle()
                        .fill(theme.border.opacity(theme.mode == .light ? 0.75 : 0.85))
                        .frame(width: 0.75, height: 38)
                        .padding(.horizontal, Theme.Spacing.md)

                    VStack(alignment: .trailing, spacing: 4) {
                        Text("Idade Atual")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)

                        Text(result.formattedChronologicalAge)
                            .vitalFont(.metricValue)
                            .foregroundStyle(theme.textPrimary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(.horizontal, Theme.Spacing.xs)

                hairlineSeparator
            }

            // D3. Velocímetro Visual de Ritmo de Envelhecimento (Pace of Aging)
            PaceOfAgingSpeedometerCard(
                paceOfAging: result.paceOfAging,
                paceLabel: result.paceLabel,
                uncertaintyYears: result.uncertaintyYears,
                evaluatedHistoryDays: result.evaluatedHistoryDays,
                accent: accent
            )

            // D4. Card de Calibração Clínica (PhenoAge)
            phenoAgeCalibrationCard(result: result)
        }
    }

    private var hairlineSeparator: some View {
        Rectangle()
            .fill(theme.border.opacity(theme.mode == .light ? 0.55 : 0.65))
            .frame(height: 0.5)
    }

    private func phenoAgeCalibrationCard(result: BiologicalAgeResult) -> some View {
        let tint = theme.biologyYoungEnd
        let hasCalibration = result.phenoAgeCalibration?.phenoAgeYears != nil

        return Button {
            isPhenoAgeSheetPresented = true
        } label: {
            HStack(spacing: Theme.Spacing.sm) {
                ZStack {
                    RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                        .fill(tint.opacity(theme.mode == .light ? 0.14 : 0.22))
                    ThemedIcon(
                        sfSymbol: hasCalibration ? "cross.vial.fill" : "drop.fill",
                        pixelAsset: .iconVial,
                        size: 24,
                        sfSize: 16,
                        weight: .semibold,
                        hierarchical: true
                    )
                    .foregroundStyle(tint)
                }
                .frame(width: 40, height: 40)

                VStack(alignment: .leading, spacing: 2) {
                    if let pheno = result.phenoAgeCalibration, let phenoAge = pheno.phenoAgeYears {
                        Text(String(format: "PhenoAge calibrada: %.1f anos", phenoAge))
                            .vitalFont(.cardTitle)
                            .foregroundStyle(theme.textPrimary)
                            .monospacedDigit()
                        Text(pheno.isAcuteInflammationWarning ? "PCR elevada • revisar coleta em repouso" : "9 biomarcadores laboratoriais ativos")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(pheno.isAcuteInflammationWarning ? theme.warningForeground : theme.textSecondary)
                    } else {
                        Text("Calibrar com Exames (PhenoAge)")
                            .vitalFont(.cardTitle)
                            .foregroundStyle(theme.textPrimary)
                        Text("9 biomarcadores laboratoriais")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                }

                Spacer(minLength: Theme.Spacing.xs)

                Image(systemName: "chevron.right")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary.opacity(0.75))
            }
            .modifier(
                BiologySurfaceCardModifier(
                    cornerRadius: 18,
                    horizontalPadding: Theme.Spacing.md,
                    verticalPadding: 13,
                    accent: tint,
                    softSurface: softElevatedSurface,
                    specularBorder: specularBorderGradient(isSelected: false, accent: tint),
                    borderWidth: 0.75
                )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - E. Seções de Fatores (`Aumentando` / `Diminuindo`)

    private func driverSections(result: BiologicalAgeResult) -> some View {
        let increasing = result.increasingDrivers
        let decreasing = result.decreasingDrivers

        return VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
            if !increasing.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    driverSectionHeader(
                        title: "Aumentando sua Idade Biológica",
                        count: increasing.count,
                        tint: theme.biologyOlderEnd
                    )

                    VStack(spacing: Theme.Spacing.sm) {
                        ForEach(increasing) { driver in
                            driverImpactCard(driver: driver, isPositiveHabit: false)
                        }
                    }
                }
            }

            if !decreasing.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    driverSectionHeader(
                        title: "Diminuindo sua Idade Biológica",
                        count: decreasing.count,
                        tint: theme.biologyYoungStart
                    )

                    VStack(spacing: Theme.Spacing.sm) {
                        ForEach(decreasing) { driver in
                            driverImpactCard(driver: driver, isPositiveHabit: true)
                        }
                    }
                }
            }

            if increasing.isEmpty && decreasing.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text("Fatores em Calibração")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(theme.textPrimary)
                    Text("Continue registrando sono, passos, treinos e VFC com seu Apple Watch para decompor cada fator da sua Idade Biológica.")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textSecondary)
                }
                .padding(Theme.Spacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(softElevatedSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    private func driverSectionHeader(title: String, count: Int, tint: Color) -> some View {
        HStack(spacing: Theme.Spacing.xs) {
            RoundedRectangle(cornerRadius: theme.isEightBit ? 0 : 99, style: .continuous)
                .fill(tint)
                .frame(width: 7, height: 7)

            Text(title)
                .vitalFont(.sectionHeader)
                .foregroundStyle(theme.textPrimary)

            Spacer(minLength: Theme.Spacing.xs)

            Text("\(count)")
                .vitalFont(.badge)
                .foregroundStyle(tint)
                .monospacedDigit()
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    tint.opacity(theme.mode == .light ? 0.12 : 0.18),
                    in: RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                )
        }
        .padding(.horizontal, 2)
    }

    private func driverImpactCard(driver: BiologicalAgeDriver, isPositiveHabit: Bool) -> some View {
        let tint = isPositiveHabit ? theme.biologyYoungStart : theme.biologyOlderStart
        let endTint = isPositiveHabit ? theme.statusGood : theme.biologyOlderEnd
        let isExpanded = expandedDriverID == driver.id
        let progress = driverProgressRatio(for: driver)

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84)) {
                    expandedDriverID = isExpanded ? nil : driver.id
                }
            } label: {
                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    HStack(alignment: .top, spacing: Theme.Spacing.sm) {
                        // Círculo pastel 42pt com ícone adaptativo (pixel art no 8-Bit)
                        ZStack {
                            RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                                .fill(tint.opacity(theme.mode == .light ? 0.14 : 0.20))
                            ThemedIcon(
                                sfSymbol: driver.symbolName,
                                pixelAsset: PixelAsset.forSymbol(driver.symbolName) ?? .iconDNA,
                                size: 24,
                                sfSize: 17,
                                weight: .semibold,
                                hierarchical: true
                            )
                            .foregroundStyle(tint)
                        }
                        .frame(width: 42, height: 42)
                        .padding(.top, 1)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
                                Text(driver.title)
                                    .vitalFont(.microBold)
                                    .foregroundStyle(tint)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)

                                Spacer(minLength: 4)

                                Image(systemName: "chevron.right")
                                    .font(Theme.Typography.captionBold)
                                    .foregroundStyle(theme.textSecondary.opacity(0.65))
                                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                            }

                            Text(driver.formattedImpact)
                                .vitalFont(.metricValue)
                                .foregroundStyle(theme.textPrimary)
                                .monospacedDigit()

                            Text(driver.explanation)
                                .font(Theme.Typography.caption)
                                .foregroundStyle(theme.textSecondary)
                                .lineSpacing(2)
                                .lineLimit(isExpanded ? nil : 2)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    // Micro-barra de progresso comparando o valor atual à meta saudável de longevidade
                    VStack(spacing: 5) {
                        if theme.isEightBit {
                            PixelLinearHPBarView(
                                progress: progress,
                                tint: tint,
                                segmentCount: 14,
                                height: 6,
                                targetFraction: 0.62
                            )
                        } else if theme.isPitWall {
                            PitWallSectorProgressBarView(
                                progress: progress,
                                tint: tint,
                                sectors: 3,
                                height: 5,
                                targetFraction: 0.62
                            )
                        } else if theme.isSolarpunk {
                            SolarpunkOrganicProgressBarView(
                                progress: progress,
                                tint: tint,
                                endTint: endTint,
                                height: 5.5,
                                targetFraction: 0.62
                            )
                        } else if theme.isArtDeco {
                            ArtDecoSteppedProgressBarView(
                                progress: progress,
                                tint: tint,
                                endTint: theme.artDecoGold,
                                height: 5.5,
                                targetFraction: 0.62
                            )
                        } else if theme.isCaliforniaSurf {
                            CaliforniaSurfStripedProgressBarView(
                                progress: progress,
                                tint: tint,
                                endTint: theme.californiaSurfMustard,
                                height: 5.5,
                                targetFraction: 0.62
                            )
                        } else {
                            GeometryReader { geo in
                                let width = geo.size.width
                                let fillWidth = max(10, width * progress)
                                let targetX = width * 0.62

                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(theme.arcTrack)
                                        .frame(height: 5)

                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [tint, endTint],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: fillWidth, height: 5)

                                    // Marcador discreto da meta saudável (62%)
                                    Capsule()
                                        .fill(theme.textSecondary.opacity(0.55))
                                        .frame(width: 1.5, height: 9)
                                        .offset(x: targetX - 0.75)
                                }
                                .frame(height: 9)
                            }
                            .frame(height: 9)
                        }

                        HStack {
                            Text(driver.observedAverageText)
                                .vitalFont(.microBold)
                                .foregroundStyle(theme.textPrimary.opacity(0.88))
                                .monospacedDigit()

                            Spacer(minLength: 8)

                            Text("Meta \(driver.targetText)")
                                .vitalFont(.microLabel)
                                .foregroundStyle(theme.textSecondary)
                                .monospacedDigit()
                        }
                    }
                    .padding(.leading, 54)
                }
                .padding(Theme.Spacing.md)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    hairlineSeparator
                        .padding(.bottom, 2)

                    if driver.isInCardiorespiratoryCluster {
                        Text("Ajustado por desconto de colinearidade cardiorrespiratória para evitar dupla contagem entre VO2max, FCR, VFC e exercício.")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let metric = historyMetric(for: driver.category) {
                        Button {
                            appState.openHistory(for: metric)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "chart.xyaxis.line")
                                    .font(Theme.Typography.captionBold)
                                Text("Abrir histórico (7/30/90d)")
                                    .font(Theme.Typography.captionBold)
                            }
                            .foregroundStyle(theme.accent)
                            .padding(.top, 2)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.bottom, Theme.Spacing.md)
                .transition(.opacity)
            }
        }
        .modifier(
            BiologySurfaceCardModifier(
                cornerRadius: 20,
                horizontalPadding: 0,
                verticalPadding: 0,
                accent: tint,
                softSurface: softElevatedSurface,
                specularBorder: specularBorderGradient(isSelected: false, accent: tint),
                borderWidth: 0.65
            )
        )
    }

    // MARK: - 4. Seção Visão Geral (Tendência Longitudinal + 3 Pilares)

    private struct LongitudinalBioPoint: Identifiable {
        let id: String
        let label: String
        let biologicalAge: Double
        let deltaYears: Double
    }

    private struct LongevityPillarSummary: Identifiable {
        let id: String
        let title: String
        let symbolName: String
        let primaryValue: String
        let detail: String
        let rating: BiologyMetricRating
        let impactText: String?
    }

    private func overviewSection(result: BiologicalAgeResult) -> some View {
        let trendPoints = buildLongitudinalTrend(currentResult: result)
        let pillars = buildThreePillars(result: result)
        let accent = theme.biologyAccentColor(for: result.deltaYears)

        return VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
            // 1. Tendência Longitudinal da Idade Biológica
            longitudinalTrendCard(result: result, points: trendPoints, accent: accent)

            // 2. Resumo dos 3 Pilares (Sono, Cardiorrespiratório, Atividade/Força)
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                Text("3 Pilares de Longevidade")
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(theme.textPrimary)
                    .padding(.horizontal, 2)

                VStack(spacing: Theme.Spacing.sm) {
                    ForEach(pillars) { pillar in
                        pillarSummaryCard(pillar)
                    }
                }
            }

            // 3. Todos os Marcadores + Referências Fisiológicas
            if !result.overviewCards.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    Text("Marcadores Individuais")
                        .vitalFont(.sectionHeader)
                        .foregroundStyle(theme.textPrimary)
                        .padding(.horizontal, 2)

                    VStack(spacing: Theme.Spacing.sm) {
                        ForEach(result.overviewCards) { card in
                            overviewMarkerRow(card)
                        }
                    }
                }
            }

            physiologicalReferencesCard(result: result)
        }
    }

    private func longitudinalTrendCard(
        result: BiologicalAgeResult,
        points: [LongitudinalBioPoint],
        accent: Color
    ) -> some View {
        let allAges = points.map(\.biologicalAge) + [result.chronologicalAgeYears]
        let minAge = max(12.0, (allAges.min() ?? result.biologicalAgeYears) - 2.0)
        let maxAge = (allAges.max() ?? result.chronologicalAgeYears) + 2.0

        return VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Tendência da Idade Biológica")
                        .vitalFont(.sectionHeader)
                        .foregroundStyle(theme.textPrimary)
                    Text("Evolução longitudinal (\(max(1, result.evaluatedHistoryDays))d avaliados)")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                        .monospacedDigit()
                }

                Spacer(minLength: Theme.Spacing.xs)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(result.formattedSignedDelta)
                        .vitalFont(.compactMetricValue)
                        .foregroundStyle(accent)
                        .monospacedDigit()
                    Text(String(format: "%.1fx ritmo", result.paceOfAging))
                        .vitalFont(.microLabel)
                        .foregroundStyle(theme.textSecondary)
                        .monospacedDigit()
                }
            }

            Chart {
                RuleMark(y: .value("Idade Atual", result.chronologicalAgeYears))
                    .lineStyle(StrokeStyle(lineWidth: (theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf) ? 1.2 : 1, dash: (theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf) ? [3, 3] : [4, 4]))
                    .foregroundStyle(theme.isArtDeco ? theme.artDecoGold.opacity(0.80) : (theme.isSolarpunk ? theme.solarpunkBrass.opacity(0.75) : (theme.isCaliforniaSurf ? theme.californiaSurfMustard.opacity(0.80) : theme.textSecondary.opacity(0.45))))

                if theme.isSolarpunk {
                    RuleMark(y: .value("BaseLatão", minAge))
                        .lineStyle(StrokeStyle(lineWidth: 1.0))
                        .foregroundStyle(theme.solarpunkBrass.opacity(0.55))
                } else if theme.isArtDeco {
                    RuleMark(y: .value("BaseOuro", minAge))
                        .lineStyle(StrokeStyle(lineWidth: 1.15))
                        .foregroundStyle(theme.artDecoGold.opacity(0.78))
                } else if theme.isCaliforniaSurf {
                    RuleMark(y: .value("BaseMostarda", minAge))
                        .lineStyle(StrokeStyle(lineWidth: 1.15))
                        .foregroundStyle(theme.californiaSurfMustard.opacity(0.72))
                }

                ForEach(points) { point in
                    AreaMark(
                        x: .value("Período", point.label),
                        yStart: .value("Base", minAge),
                        yEnd: .value("Idade Biológica", point.biologicalAge)
                    )
                    .interpolationMethod(theme.isEightBit ? .stepCenter : .catmullRom)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [accent.opacity(0.26), accent.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("Período", point.label),
                        y: .value("Idade Biológica", point.biologicalAge)
                    )
                    .interpolationMethod(theme.isEightBit ? .stepCenter : .catmullRom)
                    .lineStyle(
                        StrokeStyle(
                            lineWidth: 2.8,
                            lineCap: theme.isEightBit ? .square : .round,
                            lineJoin: theme.isEightBit ? .miter : .round
                        )
                    )
                    .foregroundStyle(accent)

                    if theme.isEightBit {
                        PointMark(
                            x: .value("Período", point.label),
                            y: .value("Idade Biológica", point.biologicalAge)
                        )
                        .symbol {
                            let isLast = point.id == points.last?.id
                            Rectangle()
                                .fill(accent)
                                .frame(width: isLast ? 9 : 6, height: isLast ? 9 : 6)
                                .overlay(Rectangle().strokeBorder(theme.pixelOuterBorder, lineWidth: 1))
                        }
                    } else if theme.isSolarpunk {
                        PointMark(
                            x: .value("Período", point.label),
                            y: .value("Idade Biológica", point.biologicalAge)
                        )
                        .symbol {
                            let isLast = point.id == points.last?.id
                            Circle()
                                .fill(
                                    RadialGradient(
                                        colors: [SolarpunkPaletteTokens.creamInk, accent],
                                        center: UnitPoint(x: 0.35, y: 0.30),
                                        startRadius: 0.5,
                                        endRadius: isLast ? 6 : 4
                                    )
                                )
                                .frame(width: isLast ? 10 : 7, height: isLast ? 10 : 7)
                                .overlay(Circle().strokeBorder(theme.solarpunkBrass, lineWidth: 1.2))
                        }
                    } else if theme.isArtDeco {
                        PointMark(
                            x: .value("Período", point.label),
                            y: .value("Idade Biológica", point.biologicalAge)
                        )
                        .symbol {
                            let isLast = point.id == points.last?.id
                            ArtDecoDiamondShape()
                                .fill(isLast ? ArtDecoPaletteTokens.goldHighlight : theme.artDecoGold)
                                .frame(width: isLast ? 11 : 8, height: isLast ? 11 : 8)
                                .overlay(
                                    ArtDecoDiamondShape()
                                        .strokeBorder(ArtDecoPaletteTokens.obsidianInk, lineWidth: 1.2)
                                )
                        }
                    } else if theme.isCaliforniaSurf {
                        PointMark(
                            x: .value("Período", point.label),
                            y: .value("Idade Biológica", point.biologicalAge)
                        )
                        .symbol {
                            let isLast = point.id == points.last?.id
                            CaliforniaSurfSunMarker(size: isLast ? 16 : 11, core: isLast ? accent : nil)
                        }
                    } else {
                        PointMark(
                            x: .value("Período", point.label),
                            y: .value("Idade Biológica", point.biologicalAge)
                        )
                        .symbolSize(point.id == points.last?.id ? 54 : 24)
                        .foregroundStyle(accent)
                    }
                }
            }
            .chartYScale(domain: minAge...maxAge)
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(theme.chartGridLine)
                    AxisValueLabel {
                        if let v = value.as(Double.self) {
                            Text(String(format: "%.0fa", v))
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundStyle(theme.chartAxisLabel)
                                .monospacedDigit()
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks { value in
                    AxisValueLabel {
                        if let s = value.as(String.self) {
                            Text(s)
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundStyle(theme.chartAxisLabel)
                        }
                    }
                }
            }
            .frame(height: 148)

            HStack(spacing: Theme.Spacing.md) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(accent)
                        .frame(width: 7, height: 7)
                    Text("Idade Biológica (\(result.formattedBiologicalAge))")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(theme.textSecondary)
                }

                Spacer(minLength: 4)

                HStack(spacing: 5) {
                    Rectangle()
                        .fill(theme.textSecondary.opacity(0.5))
                        .frame(width: 12, height: 1.5)
                    Text("Atual (\(result.formattedChronologicalAge))")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(theme.textSecondary)
                }
            }
        }
        .modifier(
            BiologySurfaceCardModifier(
                cornerRadius: 22,
                horizontalPadding: Theme.Spacing.md,
                verticalPadding: Theme.Spacing.md,
                accent: accent,
                softSurface: softElevatedSurface,
                specularBorder: specularBorderGradient(isSelected: false, accent: accent),
                borderWidth: 0.75
            )
        )
    }

    private func pillarSummaryCard(_ pillar: LongevityPillarSummary) -> some View {
        let badgeColor = ratingColor(pillar.rating)

        return HStack(spacing: Theme.Spacing.sm) {
            ZStack {
                RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                    .fill(badgeColor.opacity(theme.mode == .light ? 0.14 : 0.20))
                ThemedIcon(
                    sfSymbol: pillar.symbolName,
                    pixelAsset: PixelAsset.forSymbol(pillar.symbolName) ?? .iconDNA,
                    size: 24,
                    sfSize: 17,
                    weight: .semibold,
                    hierarchical: true
                )
                .foregroundStyle(badgeColor)
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(pillar.title)
                        .vitalFont(.cardTitle)
                        .foregroundStyle(theme.textPrimary)

                    if let impact = pillar.impactText {
                        Text(impact)
                            .vitalFont(.microBold)
                            .foregroundStyle(badgeColor)
                            .monospacedDigit()
                    }
                }

                Text(pillar.detail)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: Theme.Spacing.xs)

            VStack(alignment: .trailing, spacing: 4) {
                Text(pillar.primaryValue)
                    .vitalFont(.compactMetricValue)
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)

                Text(pillar.rating.label)
                    .vitalFont(.microLabel)
                    .foregroundStyle(badgeColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        badgeColor.opacity(0.14),
                        in: RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                    )
            }
        }
        .modifier(
            BiologySurfaceCardModifier(
                cornerRadius: 20,
                horizontalPadding: Theme.Spacing.md,
                verticalPadding: Theme.Spacing.md,
                accent: badgeColor,
                softSurface: softElevatedSurface,
                specularBorder: specularBorderGradient(isSelected: false, accent: badgeColor),
                borderWidth: 0.65
            )
        )
    }

    private func overviewMarkerRow(_ card: BiologyOverviewCard) -> some View {
        let badgeColor = ratingColor(card.rating)

        return HStack(spacing: Theme.Spacing.sm) {
            ZStack {
                RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                    .fill(badgeColor.opacity(theme.mode == .light ? 0.14 : 0.20))
                ThemedIcon(
                    sfSymbol: card.symbolName,
                    pixelAsset: PixelAsset.forSymbol(card.symbolName) ?? .iconDNA,
                    size: 22,
                    sfSize: 15,
                    weight: .semibold,
                    hierarchical: true
                )
                .foregroundStyle(badgeColor)
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 2) {
                Text(card.title)
                    .font(Theme.Typography.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(theme.textPrimary)
                Text(card.subtitle)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: Theme.Spacing.xs)

            VStack(alignment: .trailing, spacing: 3) {
                Text(card.valueText)
                    .vitalFont(.compactMetricValue)
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
                Text(card.rating.label)
                    .vitalFont(.microLabel)
                    .foregroundStyle(badgeColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(
                        badgeColor.opacity(0.14),
                        in: RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                    )
            }
        }
        .modifier(
            BiologySurfaceCardModifier(
                cornerRadius: 18,
                horizontalPadding: Theme.Spacing.md,
                verticalPadding: 12,
                accent: badgeColor,
                softSurface: softElevatedSurface,
                specularBorder: specularBorderGradient(isSelected: false, accent: badgeColor),
                borderWidth: 0.65
            )
        )
    }

    private func physiologicalReferencesCard(result: BiologicalAgeResult) -> some View {
        return VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text("Referências Fisiológicas")
                .vitalFont(.sectionHeader)
                .foregroundStyle(theme.textPrimary)
            HStack {
                Text("FCmáx (Nes/HUNT)")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textSecondary)
                Spacer()
                Text("\(result.effectiveMaxHeartRateNesHunt) bpm")
                    .font(Theme.Typography.subheadline)
                    .fontWeight(.bold)
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
            }
            hairlineSeparator
            HStack {
                Text("Idade de Condicionamento (NTNU/HUNT)")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textSecondary)
                Spacer()
                Text(String(format: "%.1f anos", result.fitnessAge.fitnessAgeYears))
                    .font(Theme.Typography.subheadline)
                    .fontWeight(.bold)
                    .foregroundStyle(theme.biologyYoungStart)
                    .monospacedDigit()
            }
        }
        .modifier(
            BiologySurfaceCardModifier(
                cornerRadius: 20,
                horizontalPadding: Theme.Spacing.md,
                verticalPadding: Theme.Spacing.md,
                accent: theme.accent,
                softSurface: softElevatedSurface,
                specularBorder: specularBorderGradient(isSelected: false, accent: theme.accent),
                borderWidth: 0.65
            )
        )
    }

    // MARK: - 5. Sheet de Metodologia Científica + Aviso Regulatório

    private func methodologySheet(result: BiologicalAgeResult) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text("Modelo de Idade Efetiva (Gompertz)")
                            .font(Theme.Typography.headline)
                            .foregroundStyle(theme.textPrimary)
                        Text("A estimativa converte desvios frente a metas saudáveis baseadas em evidências em anos equivalentes via transformação de Gompertz (Δt = ln(HR) / ln(1,09)), jamais por regressão simples de idade cronológica.")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                    .vitalCard()

                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text("Desconto de Colinearidade & Janela Dupla")
                            .font(Theme.Typography.headline)
                            .foregroundStyle(theme.textPrimary)
                        Text("Métricas do mesmo sistema fisiológico (VO2max, FC de Repouso, VFC e Minutos de Exercício) recebem fator de desconto (\(String(format: "%.2f", result.cardiorespiratoryDiscountFactor))x) e teto realista de ±10 anos. A Idade Biológica usa histórico de 90–180 dias, enquanto o Ritmo de Envelhecimento compara os últimos 30 dias à sua base.")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                    .vitalCard()

                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text("Equações NTNU/HUNT & Levine PhenoAge")
                            .font(Theme.Typography.headline)
                            .foregroundStyle(theme.textPrimary)
                        Text("A frequência cardíaca máxima usa Nes/HUNT (211 − 0,64 × Idade = \(result.effectiveMaxHeartRateNesHunt) bpm). Quando o VO2max do Apple Saúde está ausente, aplicamos a equação NTNU/HUNT. Opcionalmente, adultos >= 20 anos podem calibrar com os 9 exames do Levine PhenoAge (2018).")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                    .vitalCard()

                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Label("Aviso de Bem-Estar (ANVISA / FDA)", systemImage: "info.circle.fill")
                            .font(Theme.Typography.headline)
                            .foregroundStyle(theme.warningForeground)
                        Text(result.wellnessDisclaimer)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                    .vitalTintedCardStyle(tint: theme.warningForeground)
                }
                .padding(Theme.Spacing.md)
            }
            .background(theme.background.ignoresSafeArea())
            .navigationTitle("Como Calculamos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fechar") { isMethodologySheetPresented = false }
                        .fontWeight(.semibold)
                }
            }
        }
        .environment(\.vitalTheme, appState.themePalette)
        .preferredColorScheme(appState.selectedTheme.preferredColorScheme)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
    }

    // MARK: - Helpers

    private var softElevatedSurface: Color {
        switch theme.mode {
        case .light:
            return Color.white.opacity(0.92)
        case .darkGray:
            return theme.surface.opacity(0.92)
        case .megaDark:
            return theme.surface.opacity(0.94)
        case .eightBit, .pitWall, .solarpunk, .artDeco, .californiaSurf:
            return theme.surface
        }
    }

    /// Converte o impacto bruto do fator (âncora `0.0` na meta saudável) em progresso `[0.14 ... 1.0]`
    /// com a linha da meta posicionada em `0.62`.
    private func driverProgressRatio(for driver: BiologicalAgeDriver) -> Double {
        let raw = driver.rawImpactYears
        if raw <= 0 {
            return min(1.0, 0.62 + (abs(raw) / 2.2) * 0.38)
        } else {
            return max(0.14, 0.62 - (raw / 2.2) * 0.48)
        }
    }

    private func buildLongitudinalTrend(currentResult: BiologicalAgeResult) -> [LongitudinalBioPoint] {
        let samples = appState.historyBaselineSamples.sorted { $0.date < $1.date }
        guard samples.count >= 20 else {
            return [
                LongitudinalBioPoint(
                    id: "trend_prev",
                    label: "Base",
                    biologicalAge: currentResult.chronologicalAgeYears,
                    deltaYears: 0.0
                ),
                LongitudinalBioPoint(
                    id: "trend_now",
                    label: "Hoje",
                    biologicalAge: currentResult.biologicalAgeYears,
                    deltaYears: currentResult.deltaYears
                )
            ]
        }

        let checkpoints: [(label: String, fraction: Double)] = [
            ("-5m", 0.20),
            ("-4m", 0.36),
            ("-3m", 0.52),
            ("-2m", 0.68),
            ("-1m", 0.84)
        ]

        var points: [LongitudinalBioPoint] = []
        for cp in checkpoints {
            let count = max(7, Int((Double(samples.count) * cp.fraction).rounded()))
            let slice = Array(samples.prefix(count))
            let computed = BiologicalAgeEngine.compute(
                rawMetrics: nil,
                summary: nil,
                history: slice,
                localProfile: appState.localProfile,
                phenoAgeInput: appState.phenoAgeLabInput
            )
            points.append(
                LongitudinalBioPoint(
                    id: "trend_\(cp.label)",
                    label: cp.label,
                    biologicalAge: computed.biologicalAgeYears,
                    deltaYears: computed.deltaYears
                )
            )
        }
        points.append(
            LongitudinalBioPoint(
                id: "trend_today",
                label: "Hoje",
                biologicalAge: currentResult.biologicalAgeYears,
                deltaYears: currentResult.deltaYears
            )
        )
        return points
    }

    private func buildThreePillars(result: BiologicalAgeResult) -> [LongevityPillarSummary] {
        // 1. Pilar Sono
        let sleepCard = result.overviewCards.first { $0.id == "overview_sleep" }
        let sleepDriver = result.drivers.first { $0.category == .sleep }
        let sleepPillar = LongevityPillarSummary(
            id: "pillar_sleep",
            title: "Sono",
            symbolName: "bed.double.fill",
            primaryValue: sleepCard?.valueText ?? sleepDriver?.observedAverageText ?? "--",
            detail: sleepCard?.subtitle ?? "Regularidade e duração média vs. 7h–9h",
            rating: sleepCard?.rating ?? rating(fromImpact: sleepDriver?.impactYears),
            impactText: sleepDriver?.formattedImpact
        )

        // 2. Pilar Cardiorrespiratório (VO2max + VFC + FCR)
        let vo2Card = result.overviewCards.first { $0.id == "overview_vo2" }
        let cardioDrivers = result.drivers.filter {
            $0.category == .vo2Max || $0.category == .hrv || $0.category == .restingHR
        }
        let cardioImpactSum = cardioDrivers.reduce(0.0) { $0 + $1.impactYears }
        let cardioImpactText: String? = cardioDrivers.isEmpty ? nil : formatSignedYears(cardioImpactSum)
        let cardioPillar = LongevityPillarSummary(
            id: "pillar_cardio",
            title: "Cardiorrespiratório",
            symbolName: "heart.text.square.fill",
            primaryValue: String(format: "%.1f VO2", result.fitnessAge.estimatedVO2Peak),
            detail: String(format: "Idade aeróbia %.1f anos • VFC e FC de repouso", result.fitnessAge.fitnessAgeYears),
            rating: vo2Card?.rating ?? rating(fromImpact: cardioImpactSum),
            impactText: cardioImpactText
        )

        // 3. Pilar Atividade & Força
        let exerciseCard = result.overviewCards.first { $0.id == "overview_exercise" }
        let activityDrivers = result.drivers.filter {
            $0.category == .exercise || $0.category == .steps || $0.category == .strength || $0.category == .leanMass
        }
        let activityImpactSum = activityDrivers.reduce(0.0) { $0 + $1.impactYears }
        let activityImpactText: String? = activityDrivers.isEmpty ? nil : formatSignedYears(activityImpactSum)
        let activityPillar = LongevityPillarSummary(
            id: "pillar_activity",
            title: "Atividade & Força",
            symbolName: "figure.run",
            primaryValue: exerciseCard?.valueText ?? activityDrivers.first?.observedAverageText ?? "--",
            detail: "Volume semanal aeróbio, passos diários e preservação muscular",
            rating: exerciseCard?.rating ?? rating(fromImpact: activityImpactSum),
            impactText: activityImpactText
        )

        return [sleepPillar, cardioPillar, activityPillar]
    }

    private func formatSignedYears(_ years: Double) -> String {
        let rounded = (years * 10.0).rounded() / 10.0
        let absVal = abs(rounded)
        let unit = abs(absVal - 1.0) < 0.05 ? "ano" : "anos"
        if rounded > 0.04 {
            return String(format: "+%.1f %@", rounded, unit)
        } else if rounded < -0.04 {
            return String(format: "-%.1f %@", absVal, unit)
        }
        return "0.0 anos"
    }

    private func rating(fromImpact impact: Double?) -> BiologyMetricRating {
        guard let impact else { return .unavailable }
        if impact <= -0.6 { return .excellent }
        if impact <= 0.1 { return .good }
        if impact <= 0.6 { return .fair }
        return .attention
    }

    private func scrollToDriversIfNeeded(proxy: ScrollViewProxy) {
        guard appState.shouldScrollBiologyToDrivers else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.28)) {
                proxy.scrollTo("biology_drivers", anchor: .top)
            }
            if !appState.historyBaselineSamples.isEmpty {
                appState.shouldScrollBiologyToDrivers = false
            }
        }
    }

    private func ratingColor(_ rating: BiologyMetricRating) -> Color {
        switch rating {
        case .excellent: return theme.statusGood
        case .good: return theme.biologyYoungStart
        case .fair: return theme.statusHigh
        case .attention: return theme.statusAlert
        case .unavailable: return theme.statusNeutral
        }
    }

    private func historyMetric(for category: BiologicalAgeDriverCategory) -> HistoryMetricKind? {
        switch category {
        case .sleep: return .sleepDuration
        case .exercise, .strength: return .workoutDuration
        case .steps: return .steps
        case .hrv: return .hrvSdnn
        case .restingHR: return .sleepHeartRate
        case .vo2Max, .leanMass, .phenoAge: return nil
        }
    }
}

// MARK: - Hero Gauge Escultórico (28pt, 242pt, 270° + Bolinha Matematicamente Cravada)

private struct BiologicalAgeHeroArcView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let deltaYears: Double
    let formattedDelta: String
    let subtitleUppercase: String

    // Arco escultórico de 270° simétrico em torno do topo (12h):
    // Início em 135° (7h30) → topo 270° (0.0 / 12h) → fim em 405° / 45° (4h30)
    private let startDegrees: Double = 135
    private let sweepDegrees: Double = 270
    private let arcDiameter: CGFloat = 242
    private let strokeWidth: CGFloat = 28

    /// Ângulo em graus a partir do topo (`0°` = 12h, `-135°` = `-10 anos`, `+135°` = `+10 anos`).
    private var indicatorAngleFromTop: Double {
        let clamped = min(max(deltaYears, -10.0), 10.0)
        return (clamped / 10.0) * (sweepDegrees / 2.0)
    }

    var body: some View {
        if theme.isEightBit {
            PixelSegmentedBiologyArcView(
                deltaYears: deltaYears,
                formattedDelta: formattedDelta,
                subtitleUppercase: subtitleUppercase,
                arcDiameter: 204,
                strokeWidth: 24
            )
            .padding(.top, 2)
            .padding(.horizontal, 12)
        } else if theme.isPitWall {
            PitWallBiologyTelemetryArcView(
                deltaYears: deltaYears,
                formattedDelta: formattedDelta,
                subtitleUppercase: subtitleUppercase,
                arcDiameter: 236
            )
            .padding(.top, 6)
        } else if theme.isSolarpunk {
            SolarpunkBiologyArcView(
                deltaYears: deltaYears,
                formattedDelta: formattedDelta,
                subtitleUppercase: subtitleUppercase,
                arcDiameter: 240
            )
            .padding(.top, 6)
        } else if theme.isArtDeco {
            ArtDecoSunburstBiologyArcView(
                deltaYears: deltaYears,
                formattedDelta: formattedDelta,
                subtitleUppercase: subtitleUppercase,
                arcDiameter: 246
            )
            .padding(.top, 6)
        } else if theme.isCaliforniaSurf {
            CaliforniaSurfSolarHorizonArcView(
                deltaYears: deltaYears,
                formattedDelta: formattedDelta,
                subtitleUppercase: subtitleUppercase,
                arcDiameter: 244
            )
            .padding(.top, 6)
        } else {
            classicBody
        }
    }

    @ViewBuilder
    private var classicBody: some View {
        let accent = theme.biologyAccentColor(for: deltaYears)
        let radius = arcDiameter / 2.0
        let trimFraction = CGFloat(sweepDegrees / 360.0)

        ZStack {
            // 1. Trilho de fundo (28pt, centrado exatamente no raio = diameter / 2)
            Circle()
                .trim(from: 0, to: trimFraction)
                .stroke(
                    theme.arcTrack,
                    style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(startDegrees))

            // 2. Arco ativo multi-stop com brilho difuso sutil
            Circle()
                .trim(from: 0, to: trimFraction)
                .stroke(
                    theme.biologySculpturalArcGradient(for: deltaYears),
                    style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(startDegrees))
                .shadow(color: accent.opacity(0.26), radius: 18, x: 0, y: 4)

            // 3. Marcador superior (0.0 / Idade Cronológica) contido dentro da faixa de 28pt
            Capsule()
                .fill(Color.white.opacity(theme.mode == .light ? 0.94 : 0.88))
                .frame(width: 2.5, height: 14)
                .shadow(color: Color.black.opacity(0.22), radius: 2, x: 0, y: 0)
                .offset(y: -radius)

            // 4. Bolinha (orb 15pt com halo interno sutil) cravada no centro do traço via offset + rotação
            ZStack {
                Circle()
                    .fill(Color.white.opacity(theme.mode == .light ? 0.36 : 0.26))
                    .frame(width: 22, height: 22)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.white.opacity(0.95),
                                accent,
                                accent
                            ],
                            center: UnitPoint(x: 0.36, y: 0.30),
                            startRadius: 0.5,
                            endRadius: 9.0
                        )
                    )
                    .frame(width: 15, height: 15)
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(0.90), lineWidth: 1.75)
                    )
                    .shadow(color: Color.black.opacity(0.28), radius: 4, x: 0, y: 1.5)
            }
            .offset(y: -radius)
            .rotationEffect(.degrees(indicatorAngleFromTop))
            .animation(
                reduceMotion ? nil : .spring(response: 0.52, dampingFraction: 0.80),
                value: indicatorAngleFromTop
            )

            // 5. Centro do Gauge: número gigante 58pt Heavy Rounded (ou Silkscreen no .eightBit) + subtítulo uppercase rastreado
            VStack(spacing: 5) {
                Text(formattedDelta)
                    .vitalFont(.heroGiantNumber)
                    .tracking(theme.isEightBit ? 0 : -1.8)
                    .foregroundStyle(theme.biologyHeroNumberGradient(for: deltaYears))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .contentTransition(.numericText())

                Text(subtitleUppercase)
                    .vitalFont(.badge)
                    .tracking(theme.isEightBit ? 0.4 : 1.5)
                    .foregroundStyle(theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .offset(y: 8)
        }
        .frame(width: arcDiameter, height: arcDiameter)
        .background(
            Circle()
                .fill(theme.heroAmbientGlow(for: accent))
                .frame(width: arcDiameter + 54, height: arcDiameter + 54)
                .allowsHitTesting(false)
        )
        // Espaço externo no topo e laterais para metade do stroke (14pt) + sombra difusa nunca cortar
        .padding(.top, strokeWidth / 2.0 + 4.0)
        .padding(.horizontal, strokeWidth / 2.0 + 4.0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Diferença da Idade Biológica: \(formattedDelta) \(subtitleUppercase)")
    }
}

// MARK: - Barra Visual de Ritmo de Envelhecimento (Pace of Aging)

private struct PaceOfAgingSpeedometerCard: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let paceOfAging: Double
    let paceLabel: String
    let uncertaintyYears: Double
    let evaluatedHistoryDays: Int
    let accent: Color

    /// Normaliza `paceOfAging` na escala visual `[0.0x ... 2.0x+]`.
    private var normalizedPace: Double {
        min(max(paceOfAging / 2.0, 0.0), 1.0)
    }

    private var paceColor: Color {
        if paceOfAging <= 0.85 {
            return theme.biologyYoungStart
        } else if paceOfAging <= 1.05 {
            return theme.biologyAlignedStart
        } else if paceOfAging <= 1.35 {
            return theme.biologyOlderStart
        } else {
            return theme.biologyOlderEnd
        }
    }

    var body: some View {
        let cardSurface: Color = theme.mode == .light
            ? Color.white.opacity(0.90)
            : theme.surface.opacity(theme.isEightBit ? 1.0 : 0.88)

        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                HStack(spacing: 6) {
                    ThemedIcon(
                        sfSymbol: "speedometer",
                        pixelAsset: .iconHourglass,
                        size: 18,
                        sfSize: 13,
                        weight: .semibold,
                        hierarchical: true
                    )
                    .foregroundStyle(paceColor)

                    Text(
                        theme.isPitWall
                            ? String(format: "%.1fx • %@", paceOfAging, PitWallAeroBalanceBarView.aeroStatusLabel(for: paceOfAging))
                            : String(format: "%.1fx • %@", paceOfAging, paceLabel)
                    )
                        .vitalFont(theme.isPitWall ? .badge : .microBold)
                        .foregroundStyle(theme.isPitWall ? paceColor : theme.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }

                Spacer(minLength: 4)

                Text(String(format: "±%.1f anos • %dd", uncertaintyYears, evaluatedHistoryDays))
                    .vitalFont(.microLabel)
                    .foregroundStyle(theme.textSecondary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        theme.surfaceElevated.opacity(theme.mode == .light ? 0.95 : (theme.isEightBit ? 1.0 : 0.78)),
                        in: RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                    )
            }

            // Barra de escala visual 0.0x → 1.0x → 2.0x+ com ponto indicador vivo (ou blocos HP no .eightBit / aero no .pitWall)
            if theme.isEightBit {
                PixelPaceOfAgingBarView(
                    normalizedPace: normalizedPace,
                    paceColor: paceColor
                )
            } else if theme.isPitWall {
                PitWallAeroBalanceBarView(
                    normalizedPace: normalizedPace,
                    paceColor: paceColor
                )
            } else if theme.isSolarpunk {
                SolarpunkVitalityPaceBarView(
                    normalizedPace: normalizedPace,
                    paceColor: paceColor
                )
            } else if theme.isArtDeco {
                ArtDecoDiamondPaceBarView(
                    normalizedPace: normalizedPace,
                    paceColor: paceColor
                )
            } else if theme.isCaliforniaSurf {
                CaliforniaSurfSunPaceBarView(
                    normalizedPace: normalizedPace,
                    paceColor: paceColor
                )
            } else {
                GeometryReader { geo in
                    let width = geo.size.width
                    let dotSize: CGFloat = 14
                    let usableWidth = max(1, width - dotSize)
                    let dotOffset = usableWidth * normalizedPace

                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(
                                LinearGradient(
                                    stops: [
                                        .init(color: theme.biologyYoungStart, location: 0.0),
                                        .init(color: theme.biologyAlignedStart, location: 0.45),
                                        .init(color: theme.biologyOlderStart, location: 0.74),
                                        .init(color: theme.biologyOlderEnd, location: 1.0)
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .opacity(theme.mode == .light ? 0.82 : 0.88)
                            .frame(height: 7)

                        // Marcador central sutil de 1.0x (Equilibrado)
                        Capsule()
                            .fill(Color.white.opacity(theme.mode == .light ? 0.92 : 0.80))
                            .frame(width: 2, height: 11)
                            .offset(x: (width / 2.0) - 1.0)

                        // Ponto indicador vivo
                        Circle()
                            .fill(paceColor)
                            .frame(width: dotSize, height: dotSize)
                            .overlay(
                                Circle()
                                    .strokeBorder(Color.white.opacity(0.95), lineWidth: 2)
                            )
                            .shadow(color: paceColor.opacity(0.50), radius: 5, x: 0, y: 1)
                            .offset(x: dotOffset)
                            .animation(
                                reduceMotion ? nil : .spring(response: 0.44, dampingFraction: 0.82),
                                value: normalizedPace
                            )
                    }
                    .frame(height: dotSize)
                }
                .frame(height: 14)
            }

            HStack {
                Text("0.0x Desacelerado")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("1.0x Equilibrado")
                    .frame(maxWidth: .infinity, alignment: .center)
                Text("2.0x+ Acelerado")
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .vitalFont(.microLabel)
            .foregroundStyle(theme.textSecondary.opacity(0.88))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.82)
        }
        .modifier(
            BiologySurfaceCardModifier(
                cornerRadius: 18,
                horizontalPadding: Theme.Spacing.md,
                verticalPadding: 13,
                accent: accent,
                softSurface: cardSurface,
                specularBorder: LinearGradient(
                    stops: [
                        .init(color: theme.mode == .light ? Color.white.opacity(0.85) : Color.white.opacity(0.18), location: 0.0),
                        .init(color: accent.opacity(0.14), location: 0.50),
                        .init(color: Color.clear, location: 1.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                borderWidth: 0.75
            )
        )
    }
}

private struct BiologySurfaceCardModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let cornerRadius: CGFloat
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat
    let accent: Color
    let softSurface: Color
    let specularBorder: LinearGradient
    let borderWidth: CGFloat

    func body(content: Content) -> some View {
        if theme.isEightBit || theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf {
            content.pixelCardStyle(
                horizontalPadding: horizontalPadding,
                verticalPadding: verticalPadding,
                cornerRadius: cornerRadius
            )
        } else {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .background {
                    shape
                        .fill(softSurface)
                        .shadow(
                            color: theme.cardShadow.color.opacity(theme.mode == .light ? 0.90 : 0.70),
                            radius: theme.mode == .light ? 11 : 8,
                            x: 0,
                            y: 4
                        )
                }
                .overlay(
                    shape.strokeBorder(specularBorder, lineWidth: borderWidth)
                )
        }
    }
}
