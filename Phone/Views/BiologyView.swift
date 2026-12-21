import Charts
import SwiftUI

/// Aba Biology: idade biológica, ritmo de envelhecimento, fatores e visão geral dos marcadores.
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
                .statusBarFade()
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
        .task(id: appState.reloadKey) {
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
            .vitalAppearance(appState.selectedTheme)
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
                    theme.pillShape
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

    // MARK: - B. Seletor (`Visão Geral` | `Idade Biológica`)

    private func dualGlassSectionSelector(result: BiologicalAgeResult) -> some View {
        let bioAccent = theme.biologyAccentColor(for: result.deltaYears)

        return HStack(spacing: Theme.Spacing.sm) {
            sectionCapsule(
                .overview,
                title: "Visão Geral",
                detail: result.overviewCapsuleSummary,
                accent: theme.statusGood
            ) {
                if theme.mode.isClassic {
                    multicolorLongevityIcon
                } else {
                    ThemedIcon(sfSymbol: "camera.macro", pixelAsset: .iconDNA, size: 26)
                }
            }

            sectionCapsule(
                .biologicalAge,
                title: "Idade Biológica",
                detail: result.capsuleDeltaText,
                accent: bioAccent
            ) {
                if theme.mode.isClassic {
                    ZStack {
                        Circle()
                            .fill(bioAccent.opacity(theme.mode == .light ? 0.14 : 0.20))
                        miniSculpturalArcIcon(deltaYears: result.deltaYears)
                            .frame(width: 19, height: 19)
                    }
                } else {
                    ThemedIcon(sfSymbol: "speedometer", pixelAsset: .iconHourglass, size: 26)
                }
            }
        }
    }

    private func sectionCapsule<Icon: View>(
        _ section: BiologySection,
        title: String,
        detail: String,
        accent: Color,
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        let isSelected = appState.selectedBiologySection == section
        let iconView = icon()

        return Button {
            appState.playEightBitSound(.tap)
            withAnimation(theme.standardAnimation(reduceMotion: reduceMotion)) {
                appState.selectedBiologySection = section
            }
        } label: {
            HStack(spacing: 10) {
                iconView
                    .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .vitalFont(.microBold)
                        .foregroundStyle(theme.textPrimary)
                    Text(detail)
                        .vitalFont(.microLabel)
                        .foregroundStyle(accent)
                        .monospacedDigit()
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
            .vitalCard(
                .plain(
                    fill: isSelected ? theme.surfaceElevated : theme.surface,
                    border: isSelected ? accent.opacity(0.75) : nil,
                    lineWidth: isSelected ? 1.25 : Theme.Sizes.softBorderWidth
                ),
                horizontalPadding: 12,
                verticalPadding: 10,
                cornerRadius: 20
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
            VStack(spacing: theme.isEightBit ? 8 : Theme.Spacing.md) {
                // C. Hero Gauge Escultórico flutuando diretamente sobre o canvas editorial
                ZStack(alignment: .topTrailing) {
                    BiologicalAgeHeroArcView(
                        deltaYears: result.deltaYears,
                        formattedDelta: result.formattedSignedDelta,
                        subtitleUppercase: result.deltaSubtitleUppercase
                    )
                    .frame(maxWidth: .infinity)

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
                                in: theme.pillShape
                            )
                            .overlay {
                                theme.pillShape
                                    .strokeBorder(theme.border, lineWidth: Theme.Sizes.softBorderWidth)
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
            }

            // D2. Bloco Comparativo Limpo de 2 Colunas separado por divisor ultrafino
            VStack(spacing: theme.isEightBit ? 10 : Theme.Spacing.md) {
                VitalHairlineDivider()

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

                if result.ageIsAssumed {
                    Text("Sua data de nascimento não está no app Saúde, então a conta usa \(Int(result.chronologicalAgeYears)) anos. Coloque sua idade em Perfil.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Theme.Spacing.xs)
                }

                VitalHairlineDivider()
            }

            // D3. Velocímetro Visual de Ritmo de Envelhecimento (Pace of Aging)
            PaceOfAgingSpeedometerCard(
                paceOfAging: result.paceOfAging,
                paceLabel: result.paceLabel,
                uncertaintyYears: result.uncertaintyYears,
                evaluatedHistoryDays: result.evaluatedHistoryDays
            )

            // D4. Card de Calibração Clínica (PhenoAge)
            phenoAgeCalibrationCard(result: result)
        }
    }

    private func phenoAgeCalibrationCard(result: BiologicalAgeResult) -> some View {
        let tint = theme.biologyYoungEnd
        let hasCalibration = result.phenoAgeCalibration?.phenoAgeYears != nil

        return Button {
            isPhenoAgeSheetPresented = true
        } label: {
            HStack(spacing: Theme.Spacing.sm) {
                ZStack {
                    theme.pillShape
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
            .vitalCard(horizontalPadding: Theme.Spacing.md, verticalPadding: 13, cornerRadius: 18)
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
                        .vitalFont(.sectionHeader)
                        .foregroundStyle(theme.textPrimary)
                    Text("Continue registrando sono, passos, treinos e VFC com seu Apple Watch para decompor cada fator da sua Idade Biológica.")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textSecondary)
                }
                .vitalCard()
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
                    in: theme.pillShape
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
                            theme.pillShape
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
                                .lineLimit(isExpanded ? nil : 3)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    // Micro-barra de progresso comparando o valor atual à meta saudável de longevidade
                    VStack(spacing: 5) {
                        ThemedProgressBar(
                            progress: progress,
                            tint: tint,
                            endTint: theme.mode.isIllustrated ? theme.signatureSecondary : endTint,
                            height: 5.5,
                            targetFraction: Self.healthyTargetFraction
                        )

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
                    VitalHairlineDivider()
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
        .vitalCard(horizontalPadding: 0, verticalPadding: 0, cornerRadius: 20)
    }

    // MARK: - 4. Seção Visão Geral (Tendência Longitudinal + 3 Pilares)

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
        let trendPoints = appState.buildBiologicalAgeTrend()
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
        points: [BiologyTrendPoint],
        accent: Color
    ) -> some View {
        let allAges = points.map(\.biologicalAgeYears) + [result.chronologicalAgeYears]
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
                    .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [4, 4]))
                    .foregroundStyle((theme.signatureSecondary ?? theme.textSecondary).opacity(0.65))

                ForEach(points) { point in
                    AreaMark(
                        x: .value("Período", point.label),
                        yStart: .value("Base", minAge),
                        yEnd: .value("Idade Biológica", point.biologicalAgeYears)
                    )
                    .interpolationMethod(theme.chartInterpolation)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [accent.opacity(0.26), accent.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("Período", point.label),
                        y: .value("Idade Biológica", point.biologicalAgeYears)
                    )
                    .interpolationMethod(theme.chartInterpolation)
                    .lineStyle(theme.chartLineStyle(width: 2.8))
                    .foregroundStyle(accent)

                    PointMark(
                        x: .value("Período", point.label),
                        y: .value("Idade Biológica", point.biologicalAgeYears)
                    )
                    .symbol {
                        ThemedChartMarker(color: accent, size: point.monthsAgo == 0 ? 11 : 7)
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
                                .vitalFont(.microLabel)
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
                                .vitalFont(.microLabel)
                                .foregroundStyle(theme.chartAxisLabel)
                        }
                    }
                }
            }
            .frame(height: 148)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Tendência da idade biológica")
            .accessibilityValue("Hoje \(result.formattedBiologicalAge), idade atual \(result.formattedChronologicalAge)")

            if points.count == 1 {
                Text("A linha aparece quando houver mais de um mês de histórico no Saúde.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
            }

            HStack(spacing: Theme.Spacing.md) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(accent)
                        .frame(width: 7, height: 7)
                    Text("Idade Biológica (\(result.formattedBiologicalAge))")
                        .vitalFont(.microLabel)
                        .foregroundStyle(theme.textSecondary)
                }

                Spacer(minLength: 4)

                HStack(spacing: 5) {
                    Rectangle()
                        .fill(theme.textSecondary.opacity(0.5))
                        .frame(width: 12, height: 1.5)
                    Text("Atual (\(result.formattedChronologicalAge))")
                        .vitalFont(.microLabel)
                        .foregroundStyle(theme.textSecondary)
                }
            }
        }
        .vitalCard(horizontalPadding: Theme.Spacing.md, verticalPadding: Theme.Spacing.md, cornerRadius: 22)
    }

    private func pillarSummaryCard(_ pillar: LongevityPillarSummary) -> some View {
        let badgeColor = ratingColor(pillar.rating)

        return HStack(spacing: Theme.Spacing.sm) {
            ZStack {
                theme.pillShape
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
                        in: theme.pillShape
                    )
            }
        }
        .vitalCard(horizontalPadding: Theme.Spacing.md, verticalPadding: Theme.Spacing.md, cornerRadius: 20)
    }

    private func overviewMarkerRow(_ card: BiologyOverviewCard) -> some View {
        let badgeColor = ratingColor(card.rating)

        return HStack(spacing: Theme.Spacing.sm) {
            ZStack {
                theme.pillShape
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
                        in: theme.pillShape
                    )
            }
        }
        .vitalCard(horizontalPadding: Theme.Spacing.md, verticalPadding: 12, cornerRadius: 18)
    }

    private func physiologicalReferencesCard(result: BiologicalAgeResult) -> some View {
        return VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text("Referências Fisiológicas")
                .vitalFont(.sectionHeader)
                .foregroundStyle(theme.textPrimary)
            HStack {
                Text("FCmáx (Tanaka)")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textSecondary)
                Spacer()
                Text("\(result.estimatedMaxHeartRateBpm) bpm")
                    .font(Theme.Typography.subheadline)
                    .fontWeight(.bold)
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
            }
            VitalHairlineDivider()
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
        .vitalCard(horizontalPadding: Theme.Spacing.md, verticalPadding: Theme.Spacing.md, cornerRadius: 20)
    }

    // MARK: - 5. Sheet de Metodologia Científica + Aviso Regulatório

    private func methodologySheet(result: BiologicalAgeResult) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text("Modelo de Idade Efetiva (Gompertz)")
                            .vitalFont(.sectionHeader)
                            .foregroundStyle(theme.textPrimary)
                        Text("A estimativa converte desvios frente a metas saudáveis baseadas em evidências em anos equivalentes via transformação de Gompertz (Δt = ln(HR) / ln(1,09)), jamais por regressão simples de idade cronológica.")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                    .vitalCard()

                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text("Desconto de Colinearidade & Janela Dupla")
                            .vitalFont(.sectionHeader)
                            .foregroundStyle(theme.textPrimary)
                        Text("Métricas do mesmo sistema fisiológico (VO2max, FC de Repouso, VFC e Minutos de Exercício) recebem fator de desconto (\(String(format: "%.2f", result.cardiorespiratoryDiscountFactor))x) e teto realista de ±10 anos. A Idade Biológica usa histórico de 90–180 dias, enquanto o Ritmo de Envelhecimento compara os últimos 30 dias à sua base.")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                    .vitalCard()

                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text("Equações NTNU/HUNT & Levine PhenoAge")
                            .vitalFont(.sectionHeader)
                            .foregroundStyle(theme.textPrimary)
                        Text("A frequência cardíaca máxima usa Tanaka (208 − 0,7 × Idade = \(result.estimatedMaxHeartRateBpm) bpm) e sobe se um treino seu passar disso. Quando o VO2max do Apple Saúde está ausente, aplicamos a equação NTNU/HUNT. Opcionalmente, adultos >= 20 anos podem calibrar com os 9 exames do Levine PhenoAge (2018).")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                    .vitalCard()

                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Label("Aviso de Bem-Estar (ANVISA / FDA)", systemImage: "info.circle.fill")
                            .vitalFont(.sectionHeader)
                            .foregroundStyle(theme.warningForeground)
                        Text(result.wellnessDisclaimer)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                    .vitalCard(.tinted(theme.warningForeground))
                }
                .padding(Theme.Spacing.md)
            }
            .background(theme.background.ignoresSafeArea())
            .navigationTitle("Como Calculamos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    SheetCloseButton { isMethodologySheetPresented = false }
                }
            }
        }
        .vitalAppearance(appState.selectedTheme)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
    }

    // MARK: - Helpers

    /// Onde a barra de cada fator marca a meta saudável (impacto 0,0).
    private static let healthyTargetFraction = 0.62

    /// Impacto do fator em progresso `[0.14 ... 1.0]`, com a meta em `healthyTargetFraction`.
    private func driverProgressRatio(for driver: BiologicalAgeDriver) -> Double {
        let raw = driver.rawImpactYears
        if raw <= 0 {
            return min(1.0, Self.healthyTargetFraction + (abs(raw) / 2.2) * 0.38)
        } else {
            return max(0.14, Self.healthyTargetFraction - (raw / 2.2) * 0.48)
        }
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

// MARK: - Hero Gauge Escultórico (BiologicalAgeGaugeMetrics.hero nos 8 temas)

private struct BiologicalAgeHeroArcView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let deltaYears: Double
    let formattedDelta: String
    let subtitleUppercase: String

    var body: some View {
        let metrics = BiologicalAgeGaugeMetrics.forTheme(theme.mode)

        Group {
            if theme.isEightBit {
                PixelSegmentedBiologyArcView(deltaYears: deltaYears, formattedDelta: formattedDelta, subtitleUppercase: subtitleUppercase, metrics: metrics)
            } else if theme.isPitWall {
                PitWallBiologyTelemetryArcView(deltaYears: deltaYears, formattedDelta: formattedDelta, subtitleUppercase: subtitleUppercase, metrics: metrics)
            } else if theme.isSolarpunk {
                SolarpunkBiologyArcView(deltaYears: deltaYears, formattedDelta: formattedDelta, subtitleUppercase: subtitleUppercase, metrics: metrics)
            } else if theme.isArtDeco {
                ArtDecoSunburstBiologyArcView(deltaYears: deltaYears, formattedDelta: formattedDelta, subtitleUppercase: subtitleUppercase, metrics: metrics)
            } else if theme.isCaliforniaSurf {
                CaliforniaSurfSolarHorizonArcView(deltaYears: deltaYears, formattedDelta: formattedDelta, subtitleUppercase: subtitleUppercase, metrics: metrics)
            } else {
                classicBody(metrics: metrics)
            }
        }
        // Mesma caixa hero nos 8 temas; o vão inferior da ferradura não ocupa layout.
        .frame(width: metrics.boxSide, height: metrics.boxSide)
        .frame(height: metrics.visibleHeight, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Diferença da Idade Biológica: \(formattedDelta) \(subtitleUppercase)")
    }

    private func classicBody(metrics: BiologicalAgeGaugeMetrics) -> some View {
        let accent = theme.biologyAccentColor(for: deltaYears)
        let trimFraction = CGFloat(metrics.sweepDegrees / 360.0)
        let indicatorAngle = metrics.indicatorAngle(for: deltaYears)

        return ZStack {
            // 1. Trilho de fundo
            Circle()
                .trim(from: 0, to: trimFraction)
                .stroke(theme.arcTrack, style: StrokeStyle(lineWidth: metrics.lineWidth, lineCap: .round))
                .rotationEffect(.degrees(metrics.startDegrees))

            // 2. Arco ativo multi-stop com brilho difuso sutil
            Circle()
                .trim(from: 0, to: trimFraction)
                .stroke(
                    theme.biologySculpturalArcGradient(for: deltaYears),
                    style: StrokeStyle(lineWidth: metrics.lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(metrics.startDegrees))
                .shadow(color: accent.opacity(0.26), radius: 18, x: 0, y: 4)

            // 3. Marcador superior (0.0 / Idade Cronológica) contido dentro do traço
            Capsule()
                .fill(Color.white.opacity(theme.mode == .light ? 0.94 : 0.88))
                .frame(width: 2.5, height: 14)
                .shadow(color: Color.black.opacity(0.22), radius: 2, x: 0, y: 0)
                .offset(y: -metrics.radius)

            // 4. Bolinha (orb 15pt com halo interno sutil) cravada no centro do traço via offset + rotação
            ZStack {
                Circle()
                    .fill(Color.white.opacity(theme.mode == .light ? 0.36 : 0.26))
                    .frame(width: 22, height: 22)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.white.opacity(0.95), accent, accent],
                            center: UnitPoint(x: 0.36, y: 0.30),
                            startRadius: 0.5,
                            endRadius: 9.0
                        )
                    )
                    .frame(width: 15, height: 15)
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.90), lineWidth: 1.75))
                    .shadow(color: Color.black.opacity(0.28), radius: 4, x: 0, y: 1.5)
            }
            .offset(y: -metrics.radius)
            .rotationEffect(.degrees(indicatorAngle))
            .animation(reduceMotion ? nil : .spring(response: 0.52, dampingFraction: 0.80), value: indicatorAngle)

            // 5. Centro do Gauge
            BiologicalAgeCenterLabel(deltaYears: deltaYears, formattedDelta: formattedDelta, subtitleUppercase: subtitleUppercase)
        }
        .frame(width: metrics.arcDiameter, height: metrics.arcDiameter)
        .background(
            Circle()
                .fill(theme.heroAmbientGlow(for: accent))
                .frame(width: metrics.arcDiameter + 54, height: metrics.arcDiameter + 54)
                .allowsHitTesting(false)
        )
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

    /// Normaliza `paceOfAging` na escala visual `[0.0x ... 2.0x+]`.
    private var normalizedPace: Double {
        min(max(paceOfAging / 2.0, 0.0), 1.0)
    }

    private var paceColor: Color {
        if paceOfAging <= 0.85 {
            return theme.biologyYoungStart
        } else if paceOfAging <= 1.05 {
            return theme.biologyAlignedStart
        } else if paceOfAging <= 1.2 {
            return theme.biologyOlderStart
        } else {
            return theme.biologyOlderEnd
        }
    }

    var body: some View {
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
                        in: theme.pillShape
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
        .vitalCard(horizontalPadding: Theme.Spacing.md, verticalPadding: 13, cornerRadius: 18)
    }
}
