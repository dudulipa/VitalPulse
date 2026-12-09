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
            theme.background.ignoresSafeArea()

            editorialTopAtmosphere(color: ambientColor)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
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
        }
        let midRadialOpacity: Double = switch theme.mode {
        case .light: 0.06
        case .darkGray: 0.09
        case .megaDark: 0.11
        }
        let linearTopOpacity: Double = switch theme.mode {
        case .light: 0.10
        case .darkGray: 0.14
        case .megaDark: 0.16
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
                        .font(Theme.Typography.largeTitle)
                        .tracking(-0.5)
                        .foregroundStyle(theme.textPrimary)

                    if appState.isLoadingHistory {
                        ProgressView()
                            .tint(theme.accent)
                            .scaleEffect(0.82)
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
                    Circle()
                        .fill(theme.surfaceElevated.opacity(theme.mode == .light ? 0.85 : 0.72))
                    if let initials = appState.localProfile.initials {
                        Text(initials)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.textPrimary)
                    } else {
                        Image(systemName: "person.fill")
                            .font(.system(size: 14, weight: .semibold))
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
        let selectorShape = RoundedRectangle(cornerRadius: 20, style: .continuous)

        return HStack(spacing: Theme.Spacing.sm) {
            // Cápsula Esquerda: Visão Geral
            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.84)) {
                    appState.selectedBiologySection = .overview
                }
            } label: {
                HStack(spacing: 10) {
                    multicolorLongevityIcon
                        .frame(width: 34, height: 34)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Visão Geral")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(1)
                        Text(result.overviewCapsuleSummary)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(theme.statusGood)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(
                    selectorCapsuleFill(isSelected: isOverview, accent: theme.statusGood),
                    in: selectorShape
                )
                .overlay(
                    selectorShape
                        .strokeBorder(
                            specularBorderGradient(isSelected: isOverview, accent: theme.statusGood),
                            lineWidth: isOverview ? 1.25 : 0.75
                        )
                )
                .shadow(
                    color: isOverview ? theme.cardShadow.color : .clear,
                    radius: isOverview ? 10 : 0,
                    x: 0,
                    y: isOverview ? 4 : 0
                )
                .contentShape(selectorShape)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isOverview ? .isSelected : [])

            // Cápsula Direita: Idade Biológica
            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.84)) {
                    appState.selectedBiologySection = .biologicalAge
                }
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(bioAccent.opacity(theme.mode == .light ? 0.14 : 0.20))
                        miniSculpturalArcIcon(deltaYears: result.deltaYears)
                            .frame(width: 19, height: 19)
                    }
                    .frame(width: 34, height: 34)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Idade Biológica")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                        Text(result.capsuleDeltaText)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(bioAccent)
                            .monospacedDigit()
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(
                    selectorCapsuleFill(isSelected: isBioAge, accent: bioAccent),
                    in: selectorShape
                )
                .overlay(
                    selectorShape
                        .strokeBorder(
                            specularBorderGradient(isSelected: isBioAge, accent: bioAccent),
                            lineWidth: isBioAge ? 1.25 : 0.75
                        )
                )
                .shadow(
                    color: isBioAge ? theme.cardShadow.color : .clear,
                    radius: isBioAge ? 10 : 0,
                    x: 0,
                    y: isBioAge ? 4 : 0
                )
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

        return VStack(spacing: Theme.Spacing.lg) {
            // C. Hero Gauge Escultórico flutuando diretamente sobre o canvas editorial
            ZStack(alignment: .topTrailing) {
                BiologicalAgeHeroArcView(
                    deltaYears: result.deltaYears,
                    formattedDelta: result.formattedSignedDelta,
                    subtitleUppercase: result.deltaSubtitleUppercase
                )
                .frame(maxWidth: .infinity)
                .padding(.top, Theme.Spacing.xs)

                // Botão (i) discreto no canto superior direito da área do gauge
                Button {
                    isMethodologySheetPresented = true
                } label: {
                    Image(systemName: "info.circle")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(theme.textSecondary)
                        .frame(width: 34, height: 34)
                        .background(
                            theme.surface.opacity(theme.mode == .light ? 0.78 : 0.56),
                            in: Circle()
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    specularBorderGradient(isSelected: false, accent: accent),
                                    lineWidth: 0.75
                                )
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Metodologia científica e aviso de bem-estar")
            }

            // D1. Tipografia Editorial Forte (sem moldura pesada)
            VStack(spacing: Theme.Spacing.xs) {
                Text(result.headline)
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .tracking(-0.35)
                    .foregroundStyle(theme.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Text(result.narrative)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3.5)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Theme.Spacing.xs)
            }

            // D2. Bloco Comparativo Limpo de 2 Colunas separado por divisor ultrafino
            VStack(spacing: Theme.Spacing.md) {
                hairlineSeparator

                HStack(alignment: .center, spacing: 0) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Idade Biológica")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)

                        Text(result.formattedBiologicalAge)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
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
                            .font(.system(size: 22, weight: .bold, design: .rounded))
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
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let tint = theme.biologyYoungEnd
        let hasCalibration = result.phenoAgeCalibration?.phenoAgeYears != nil

        return Button {
            isPhenoAgeSheetPresented = true
        } label: {
            HStack(spacing: Theme.Spacing.sm) {
                ZStack {
                    Circle()
                        .fill(tint.opacity(theme.mode == .light ? 0.14 : 0.22))
                    Image(systemName: hasCalibration ? "cross.vial.fill" : "drop.fill")
                        .symbolRenderingMode(.hierarchical)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 40, height: 40)

                VStack(alignment: .leading, spacing: 2) {
                    if let pheno = result.phenoAgeCalibration, let phenoAge = pheno.phenoAgeYears {
                        Text(String(format: "PhenoAge calibrada: %.1f anos", phenoAge))
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.textPrimary)
                            .monospacedDigit()
                        Text(pheno.isAcuteInflammationWarning ? "PCR elevada • revisar coleta em repouso" : "9 biomarcadores laboratoriais ativos")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(pheno.isAcuteInflammationWarning ? theme.warningForeground : theme.textSecondary)
                    } else {
                        Text("Calibrar com Exames (PhenoAge)")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.textPrimary)
                        Text("9 biomarcadores laboratoriais")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                }

                Spacer(minLength: Theme.Spacing.xs)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.textSecondary.opacity(0.75))
            }
            .padding(.horizontal, Theme.Spacing.md)
            .padding(.vertical, 13)
            .background(softElevatedSurface, in: shape)
            .overlay(
                shape.strokeBorder(
                    specularBorderGradient(isSelected: false, accent: tint),
                    lineWidth: 0.75
                )
            )
            .shadow(
                color: theme.cardShadow.color.opacity(theme.mode == .light ? 0.9 : 0.7),
                radius: theme.mode == .light ? 12 : 8,
                x: 0,
                y: 4
            )
            .contentShape(shape)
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
            Circle()
                .fill(tint)
                .frame(width: 7, height: 7)

            Text(title)
                .font(Theme.Typography.headline)
                .foregroundStyle(theme.textPrimary)

            Spacer(minLength: Theme.Spacing.xs)

            Text("\(count)")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
                .monospacedDigit()
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(tint.opacity(theme.mode == .light ? 0.12 : 0.18), in: Capsule())
        }
        .padding(.horizontal, 2)
    }

    private func driverImpactCard(driver: BiologicalAgeDriver, isPositiveHabit: Bool) -> some View {
        let tint = isPositiveHabit ? theme.biologyYoungStart : theme.biologyOlderStart
        let endTint = isPositiveHabit ? theme.statusGood : theme.biologyOlderEnd
        let isExpanded = expandedDriverID == driver.id
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        let progress = driverProgressRatio(for: driver)

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84)) {
                    expandedDriverID = isExpanded ? nil : driver.id
                }
            } label: {
                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    HStack(alignment: .top, spacing: Theme.Spacing.sm) {
                        // Círculo pastel 42pt com SF Symbol hierárquico colorido
                        ZStack {
                            Circle()
                                .fill(tint.opacity(theme.mode == .light ? 0.14 : 0.20))
                            Image(systemName: driver.symbolName)
                                .symbolRenderingMode(.hierarchical)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(tint)
                        }
                        .frame(width: 42, height: 42)
                        .padding(.top, 1)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
                                Text(driver.title)
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(tint)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)

                                Spacer(minLength: 4)

                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(theme.textSecondary.opacity(0.65))
                                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                            }

                            Text(driver.formattedImpact)
                                .font(.system(size: 21, weight: .bold, design: .rounded))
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

                        HStack {
                            Text(driver.observedAverageText)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(theme.textPrimary.opacity(0.88))
                                .monospacedDigit()

                            Spacer(minLength: 8)

                            Text("Meta \(driver.targetText)")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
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
                            .font(.system(size: 11))
                            .foregroundStyle(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let metric = historyMetric(for: driver.category) {
                        Button {
                            appState.openHistory(for: metric)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "chart.xyaxis.line")
                                    .font(.system(size: 12, weight: .semibold))
                                Text("Abrir histórico (7/30/90d)")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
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
        .background(softElevatedSurface, in: shape)
        .overlay(
            shape.strokeBorder(
                specularBorderGradient(isSelected: false, accent: tint),
                lineWidth: 0.65
            )
        )
        .shadow(
            color: theme.cardShadow.color.opacity(theme.mode == .light ? 0.95 : 0.72),
            radius: theme.mode == .light ? 12 : 8,
            x: 0,
            y: 4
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
                    .font(Theme.Typography.headline)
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
                        .font(Theme.Typography.headline)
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
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        let allAges = points.map(\.biologicalAge) + [result.chronologicalAgeYears]
        let minAge = max(12.0, (allAges.min() ?? result.biologicalAgeYears) - 2.0)
        let maxAge = (allAges.max() ?? result.chronologicalAgeYears) + 2.0

        return VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Tendência da Idade Biológica")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(theme.textPrimary)
                    Text("Evolução longitudinal (\(max(1, result.evaluatedHistoryDays))d avaliados)")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                        .monospacedDigit()
                }

                Spacer(minLength: Theme.Spacing.xs)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(result.formattedSignedDelta)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(accent)
                        .monospacedDigit()
                    Text(String(format: "%.1fx ritmo", result.paceOfAging))
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.textSecondary)
                        .monospacedDigit()
                }
            }

            Chart {
                RuleMark(y: .value("Idade Atual", result.chronologicalAgeYears))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(theme.textSecondary.opacity(0.45))

                ForEach(points) { point in
                    AreaMark(
                        x: .value("Período", point.label),
                        yStart: .value("Base", minAge),
                        yEnd: .value("Idade Biológica", point.biologicalAge)
                    )
                    .interpolationMethod(.catmullRom)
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
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
                    .foregroundStyle(accent)

                    PointMark(
                        x: .value("Período", point.label),
                        y: .value("Idade Biológica", point.biologicalAge)
                    )
                    .symbolSize(point.id == points.last?.id ? 54 : 24)
                    .foregroundStyle(accent)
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
        .padding(Theme.Spacing.md)
        .background(softElevatedSurface, in: shape)
        .overlay(
            shape.strokeBorder(
                specularBorderGradient(isSelected: false, accent: accent),
                lineWidth: 0.75
            )
        )
        .shadow(
            color: theme.cardShadow.color.opacity(theme.mode == .light ? 0.95 : 0.72),
            radius: theme.mode == .light ? 12 : 8,
            x: 0,
            y: 4
        )
    }

    private func pillarSummaryCard(_ pillar: LongevityPillarSummary) -> some View {
        let badgeColor = ratingColor(pillar.rating)
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)

        return HStack(spacing: Theme.Spacing.sm) {
            ZStack {
                Circle()
                    .fill(badgeColor.opacity(theme.mode == .light ? 0.14 : 0.20))
                Image(systemName: pillar.symbolName)
                    .symbolRenderingMode(.hierarchical)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(badgeColor)
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(pillar.title)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.textPrimary)

                    if let impact = pillar.impactText {
                        Text(impact)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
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
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)

                Text(pillar.rating.label)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(badgeColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(badgeColor.opacity(0.14), in: Capsule())
            }
        }
        .padding(Theme.Spacing.md)
        .background(softElevatedSurface, in: shape)
        .overlay(
            shape.strokeBorder(
                specularBorderGradient(isSelected: false, accent: badgeColor),
                lineWidth: 0.65
            )
        )
        .shadow(
            color: theme.cardShadow.color.opacity(theme.mode == .light ? 0.90 : 0.68),
            radius: theme.mode == .light ? 10 : 7,
            x: 0,
            y: 3
        )
    }

    private func overviewMarkerRow(_ card: BiologyOverviewCard) -> some View {
        let badgeColor = ratingColor(card.rating)
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

        return HStack(spacing: Theme.Spacing.sm) {
            ZStack {
                Circle()
                    .fill(badgeColor.opacity(theme.mode == .light ? 0.14 : 0.20))
                Image(systemName: card.symbolName)
                    .symbolRenderingMode(.hierarchical)
                    .font(.system(size: 15, weight: .semibold))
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
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
                Text(card.rating.label)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(badgeColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(badgeColor.opacity(0.14), in: Capsule())
            }
        }
        .padding(.horizontal, Theme.Spacing.md)
        .padding(.vertical, 12)
        .background(softElevatedSurface, in: shape)
        .overlay(
            shape.strokeBorder(
                specularBorderGradient(isSelected: false, accent: badgeColor),
                lineWidth: 0.65
            )
        )
    }

    private func physiologicalReferencesCard(result: BiologicalAgeResult) -> some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text("Referências Fisiológicas")
                .font(Theme.Typography.headline)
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
        .padding(Theme.Spacing.md)
        .background(softElevatedSurface, in: shape)
        .overlay(
            shape.strokeBorder(
                specularBorderGradient(isSelected: false, accent: theme.accent),
                lineWidth: 0.65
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

            // 5. Centro do Gauge: número gigante 58pt Heavy Rounded + subtítulo uppercase rastreado
            VStack(spacing: 5) {
                Text(formattedDelta)
                    .font(.system(size: 58, weight: .heavy, design: .rounded))
                    .tracking(-1.8)
                    .foregroundStyle(theme.biologyHeroNumberGradient(for: deltaYears))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .contentTransition(.numericText())

                Text(subtitleUppercase)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .tracking(1.5)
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
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let cardSurface: Color = theme.mode == .light
            ? Color.white.opacity(0.90)
            : theme.surface.opacity(0.88)

        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                HStack(spacing: 6) {
                    Image(systemName: "speedometer")
                        .symbolRenderingMode(.hierarchical)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(paceColor)

                    Text(String(format: "%.1fx • %@", paceOfAging, paceLabel))
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }

                Spacer(minLength: 4)

                Text(String(format: "±%.1f anos • %dd", uncertaintyYears, evaluatedHistoryDays))
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.textSecondary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(theme.surfaceElevated.opacity(theme.mode == .light ? 0.95 : 0.78), in: Capsule())
            }

            // Barra de escala visual 0.0x → 1.0x → 2.0x+ com ponto indicador vivo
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

            HStack {
                Text("0.0x Desacelerado")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("1.0x Equilibrado")
                    .frame(maxWidth: .infinity, alignment: .center)
                Text("2.0x+ Acelerado")
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundStyle(theme.textSecondary.opacity(0.88))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.82)
        }
        .padding(.horizontal, Theme.Spacing.md)
        .padding(.vertical, 13)
        .background(cardSurface, in: shape)
        .overlay(
            shape.strokeBorder(
                LinearGradient(
                    stops: [
                        .init(color: theme.mode == .light ? Color.white.opacity(0.85) : Color.white.opacity(0.18), location: 0.0),
                        .init(color: accent.opacity(0.14), location: 0.50),
                        .init(color: Color.clear, location: 1.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.75
            )
        )
        .shadow(
            color: theme.cardShadow.color.opacity(theme.mode == .light ? 0.90 : 0.68),
            radius: theme.mode == .light ? 10 : 7,
            x: 0,
            y: 3
        )
    }
}
