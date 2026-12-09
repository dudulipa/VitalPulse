import SwiftUI

/// Nova aba `Biology` (v4):
/// - Seletor superior duplo em cápsulas Liquid Glass (`Visão Geral` | `Idade Biológica`)
/// - Hero Semicírculo / Arco Aberto (~280°) da Idade Biológica com tracinho superior `|` (`0.0`),
///   ponto posicionado ao longo do arco, delta gigante colorido, título editorial, rodapé 2 colunas
///   (`Idade Biológica` / `"Abaixo de 18"` | `Idade Atual`), Ritmo de Envelhecimento e botão PhenoAge
/// - Seções transparentes de fatores: `Aumentando sua Idade Biológica` e `Diminuindo sua Idade Biológica`
struct BiologyView: View {
    @Bindable var appState: AppState
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isMethodologySheetPresented: Bool = false
    @State private var isPhenoAgeSheetPresented: Bool = false
    @State private var expandedDriverID: String?

    var body: some View {
        let result = appState.buildBiologicalAgeResult()

        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                    topHeaderRow
                    dualGlassSectionSelector(result: result)

                    if appState.selectedBiologySection == .biologicalAge {
                        biologicalAgeHeroCard(result: result)

                        driverSections(result: result)
                            .id("biology_drivers")
                    } else {
                        overviewSection(result: result)
                    }

                    Text(result.wellnessDisclaimer)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Theme.Spacing.xxs)
                }
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.top, Theme.Spacing.xs)
                .padding(.bottom, Theme.Sizes.nativeTabScrollBottomPadding)
            }
            .background(theme.background.ignoresSafeArea())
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

    // MARK: - Top Header

    private var topHeaderRow: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: Theme.Spacing.xs) {
                    Text("Biology")
                        .font(Theme.Typography.largeTitle)
                        .foregroundStyle(theme.textPrimary)

                    if appState.isLoadingHistory {
                        ProgressView()
                            .tint(theme.accent)
                            .scaleEffect(0.85)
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
                        .fill(theme.surfaceElevated)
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

    // MARK: - 1. Seletor Superior Duplo em Cápsulas Glass (`Visão Geral` | `Idade Biológica`)

    private func dualGlassSectionSelector(result: BiologicalAgeResult) -> some View {
        let isOverview = appState.selectedBiologySection == .overview
        let isBioAge = appState.selectedBiologySection == .biologicalAge
        let bioAccent = theme.biologyAccentColor(for: result.deltaYears)

        return VitalGlassContainer(spacing: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.sm) {
                // Cápsula Esquerda: Visão Geral
                Button {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.85)) {
                        appState.selectedBiologySection = .overview
                    }
                } label: {
                    HStack(spacing: 10) {
                        multicolorFloralIcon
                            .frame(width: 32, height: 32)

                        VStack(alignment: .leading, spacing: 1) {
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
                        isOverview ? theme.surface : theme.surface.opacity(0.45),
                        in: Capsule()
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                isOverview ? theme.accent.opacity(0.65) : theme.border,
                                lineWidth: isOverview ? 1.5 : Theme.Sizes.borderWidth
                            )
                    )
                    .vitalGlassCapsule(interactive: true)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOverview ? .isSelected : [])

                // Cápsula Direita: Idade Biológica
                Button {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.85)) {
                        appState.selectedBiologySection = .biologicalAge
                    }
                } label: {
                    HStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(bioAccent.opacity(0.16))
                            miniArcIcon(accent: bioAccent)
                                .frame(width: 18, height: 18)
                        }
                        .frame(width: 32, height: 32)

                        VStack(alignment: .leading, spacing: 1) {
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
                        isBioAge ? theme.surface : theme.surface.opacity(0.45),
                        in: Capsule()
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                isBioAge ? bioAccent.opacity(0.70) : theme.border,
                                lineWidth: isBioAge ? 1.5 : Theme.Sizes.borderWidth
                            )
                    )
                    .vitalGlassCapsule(interactive: true)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isBioAge ? .isSelected : [])
            }
        }
    }

    private var multicolorFloralIcon: some View {
        ZStack {
            Circle()
                .fill(theme.surfaceElevated)
            Circle()
                .stroke(
                    AngularGradient(
                        colors: [
                            theme.biologyYoungStart,
                            theme.statusGood,
                            theme.strainStart,
                            theme.biologyYoungEnd,
                            theme.biologyYoungStart
                        ],
                        center: .center
                    ),
                    lineWidth: 2.5
                )
                .padding(3)
            Image(systemName: "sparkles")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(theme.biologyYoungEnd)
        }
    }

    private func miniArcIcon(accent: Color) -> some View {
        Circle()
            .trim(from: 0.14, to: 0.86)
            .stroke(accent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            .rotationEffect(.degrees(90))
    }

    // MARK: - 2. Hero Semicírculo / Arco Aberto (~280°) da Idade Biológica

    private func biologicalAgeHeroCard(result: BiologicalAgeResult) -> some View {
        let accent = theme.biologyAccentColor(for: result.deltaYears)
        let shadow = theme.cardShadow

        return VStack(spacing: Theme.Spacing.md) {
            ZStack(alignment: .topTrailing) {
                // Arco aberto (~280°) + número gigante central + subtítulo uppercase
                BiologicalAgeHeroArcView(
                    deltaYears: result.deltaYears,
                    formattedDelta: result.formattedSignedDelta,
                    subtitleUppercase: result.deltaSubtitleUppercase
                )
                .frame(maxWidth: .infinity)
                .padding(.top, Theme.Spacing.xs)

                // Botão discreto (i) no canto superior direito
                Button {
                    isMethodologySheetPresented = true
                } label: {
                    Image(systemName: "info.circle")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(theme.textSecondary)
                        .frame(width: 34, height: 34)
                        .background(theme.surfaceElevated.opacity(0.85), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Metodologia científica e aviso de bem-estar")
            }

            // Título editorial forte + parágrafo encorajador orientado a hábitos
            VStack(spacing: Theme.Spacing.xs) {
                Text(result.headline)
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .tracking(-0.3)
                    .foregroundStyle(theme.textPrimary)
                    .multilineTextAlignment(.center)

                Text(result.narrative)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, Theme.Spacing.xs)

            VitalHairlineDivider()

            // Rodapé de 2 colunas: Idade Biológica (esq) | Idade Atual (dir)
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Idade Biológica")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)

                    Text(result.formattedBiologicalAge)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(accent)
                        .monospacedDigit()
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Rectangle()
                    .fill(theme.border)
                    .frame(width: 1, height: 34)

                VStack(alignment: .trailing, spacing: 3) {
                    Text("Idade Atual")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)

                    Text(result.formattedChronologicalAge)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.textPrimary)
                        .monospacedDigit()
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, Theme.Spacing.xs)

            // Pílula discreta do Ritmo de Envelhecimento (Pace 30d) + incerteza dinâmica
            HStack(spacing: Theme.Spacing.xs) {
                HStack(spacing: 5) {
                    Image(systemName: "speedometer")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(accent)
                    Text(String(format: "Ritmo %.1fx • %@", result.paceOfAging, result.paceLabel))
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.textPrimary)
                        .monospacedDigit()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(theme.surfaceElevated, in: Capsule())

                Spacer(minLength: 4)

                Text(String(format: "±%.1f anos (%dd)", result.uncertaintyYears, result.evaluatedHistoryDays))
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(theme.textSecondary)
                    .monospacedDigit()
            }

            // Botão opcional "Calibrar com Exames (PhenoAge)"
            Button {
                isPhenoAgeSheetPresented = true
            } label: {
                HStack(spacing: Theme.Spacing.xs) {
                    Image(systemName: "flask.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(theme.biologyYoungEnd)

                    if let pheno = result.phenoAgeCalibration, let phenoAge = pheno.phenoAgeYears {
                        Text(String(format: "PhenoAge calibrada: %.1f anos", phenoAge))
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(theme.textPrimary)
                            .monospacedDigit()
                    } else {
                        Text("Calibrar com Exames (PhenoAge)")
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(theme.textPrimary)
                    }

                    Spacer(minLength: 0)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(theme.textSecondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(theme.surfaceElevated, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(theme.border, lineWidth: Theme.Sizes.softBorderWidth)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(Theme.Spacing.md)
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(theme.border, lineWidth: Theme.Sizes.borderWidth)
        )
        .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
    }

    // MARK: - 3. Seções de Fatores (`Aumentando` / `Diminuindo`)

    private func driverSections(result: BiologicalAgeResult) -> some View {
        let increasing = result.increasingDrivers
        let decreasing = result.decreasingDrivers

        return VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
            if !increasing.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    Text("Aumentando sua Idade Biológica")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(theme.textPrimary)

                    VStack(spacing: Theme.Spacing.sm) {
                        ForEach(increasing) { driver in
                            driverImpactCard(driver: driver, isPositiveHabit: false)
                        }
                    }
                }
            }

            if !decreasing.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    Text("Diminuindo sua Idade Biológica")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(theme.textPrimary)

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
                .vitalCard()
            }
        }
    }

    private func driverImpactCard(driver: BiologicalAgeDriver, isPositiveHabit: Bool) -> some View {
        let tint = isPositiveHabit ? theme.biologyYoungStart : theme.biologyOlderStart
        let isExpanded = expandedDriverID == driver.id
        let shadow = theme.cardShadow

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.85)) {
                    expandedDriverID = isExpanded ? nil : driver.id
                }
            } label: {
                HStack(alignment: .top, spacing: Theme.Spacing.sm) {
                    // Círculo pastel à esquerda com ícone colorido
                    ZStack {
                        Circle()
                            .fill(tint.opacity(theme.mode == .light ? 0.14 : 0.22))
                        Image(systemName: driver.symbolName)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(tint)
                    }
                    .frame(width: 42, height: 42)
                    .padding(.top, 2)

                    // Título colorido + impacto grande em negrito + 2-3 linhas explicativas
                    VStack(alignment: .leading, spacing: 4) {
                        Text(driver.title)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(tint)
                            .lineLimit(2)

                        Text(driver.formattedImpact)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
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

                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.textSecondary.opacity(0.75))
                        .padding(.top, 6)
                }
                .padding(Theme.Spacing.md)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    VitalHairlineDivider(leadingInset: Theme.Spacing.md)

                    HStack {
                        Text("Sua média")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                        Spacer()
                        Text(driver.observedAverageText)
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(theme.textPrimary)
                            .monospacedDigit()
                    }

                    HStack {
                        Text("Meta saudável")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                        Spacer()
                        Text(driver.targetText)
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(tint)
                            .monospacedDigit()
                    }

                    if driver.isInCardiorespiratoryCluster {
                        Text("Ajustado por desconto de colinearidade cardiorrespiratória para evitar dupla contagem entre VO2max, FCR, VFC e exercício.")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.textSecondary)
                            .padding(.top, 2)
                    }

                    if let metric = historyMetric(for: driver.category) {
                        Button {
                            appState.openHistory(for: metric)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "chart.xyaxis.line")
                                    .font(.system(size: 11, weight: .semibold))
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
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(theme.border, lineWidth: Theme.Sizes.borderWidth)
        )
        .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
    }

    // MARK: - 4. Seção Visão Geral (Cápsula Esquerda)

    private func overviewSection(result: BiologicalAgeResult) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Marcadores de Longevidade")
                .font(Theme.Typography.headline)
                .foregroundStyle(theme.textPrimary)

            VStack(spacing: Theme.Spacing.sm) {
                ForEach(result.overviewCards) { card in
                    let badgeColor = ratingColor(card.rating)
                    HStack(spacing: Theme.Spacing.sm) {
                        ZStack {
                            Circle()
                                .fill(badgeColor.opacity(theme.mode == .light ? 0.14 : 0.22))
                            Image(systemName: card.symbolName)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(badgeColor)
                        }
                        .frame(width: 42, height: 42)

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
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(badgeColor)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(badgeColor.opacity(0.14), in: Capsule())
                        }
                    }
                    .vitalCard(padding: Theme.Spacing.md, cornerRadius: 22)
                }
            }

            // Card rápido de FCmáx Nes/HUNT + Fitness Age NTNU/HUNT
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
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
            .vitalCard(padding: Theme.Spacing.md, cornerRadius: 22)
        }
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
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fechar") { isMethodologySheetPresented = false }
                        .vitalGlassButtonStyle()
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
    }

    // MARK: - Helpers

    private func scrollToDriversIfNeeded(proxy: ScrollViewProxy) {
        guard appState.shouldScrollBiologyToDrivers else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.40) {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.28)) {
                proxy.scrollTo("biology_drivers", anchor: .top)
            }
            appState.shouldScrollBiologyToDrivers = false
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

// MARK: - Hero Arco Aberto (~280°) da Idade Biológica

private struct BiologicalAgeHeroArcView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let deltaYears: Double
    let formattedDelta: String
    let subtitleUppercase: String

    // Arco de 280° simétrico em torno do topo (270°):
    // Início em 130° (inferior-esquerdo) → topo 270° (0.0) → fim em 410° / 50° (inferior-direito)
    private let startDegrees: Double = 130
    private let sweepDegrees: Double = 280
    private let arcDiameter: CGFloat = 228
    private let strokeWidth: CGFloat = 18

    /// Posição normalizada `[0 ... 1]` ao longo do arco (0.5 = topo `0.0`, 0.0 = `-10`, 1.0 = `+10`).
    private var normalizedMarkerPosition: Double {
        let clamped = min(max(deltaYears, -10.0), 10.0)
        return (clamped + 10.0) / 20.0
    }

    private var markerAngleRadians: Double {
        let angleDeg = startDegrees + (normalizedMarkerPosition * sweepDegrees)
        return angleDeg * .pi / 180.0
    }

    var body: some View {
        let accent = theme.biologyAccentColor(for: deltaYears)
        let radius = arcDiameter / 2.0
        let centerX = arcDiameter / 2.0
        let centerY = arcDiameter / 2.0
        let dotX = centerX + CGFloat(cos(markerAngleRadians)) * radius
        let dotY = centerY + CGFloat(sin(markerAngleRadians)) * radius

        ZStack {
            // Brilho ambiente muito suave no interior do arco
            Circle()
                .fill(theme.heroAmbientGlow(for: accent))
                .frame(width: arcDiameter + 18, height: arcDiameter + 18)

            // Trilha de fundo do arco 280°
            Circle()
                .trim(from: 0, to: CGFloat(sweepDegrees / 360.0))
                .stroke(
                    theme.arcTrack,
                    style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(startDegrees))
                .frame(width: arcDiameter, height: arcDiameter)

            // Arco principal em gradiente pastel suave
            Circle()
                .trim(from: 0, to: CGFloat(sweepDegrees / 360.0))
                .stroke(
                    theme.biologyArcGradient(for: deltaYears),
                    style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round)
                )
                .opacity(theme.mode == .light ? 0.85 : 0.92)
                .rotationEffect(.degrees(startDegrees))
                .frame(width: arcDiameter, height: arcDiameter)

            // Tracinho central superior `|` marcando exatamente a idade cronológica (0.0)
            Capsule()
                .fill(theme.textPrimary.opacity(0.65))
                .frame(width: 2.5, height: 14)
                .position(x: centerX, y: centerY - radius)

            // Ponto circular colorido posicionado ao longo do arco conforme o delta
            ZStack {
                Circle()
                    .fill(accent.opacity(0.32))
                    .frame(width: 28, height: 28)

                Circle()
                    .fill(theme.rangeIndicatorDotCenter)
                    .frame(width: 18, height: 18)
                    .overlay(
                        Circle()
                            .strokeBorder(accent, lineWidth: 4.5)
                    )
                    .shadow(color: accent.opacity(0.45), radius: 5, x: 0, y: 2)
            }
            .position(x: dotX, y: dotY)
            .animation(
                reduceMotion ? nil : .spring(response: 0.50, dampingFraction: 0.80),
                value: normalizedMarkerPosition
            )

            // Centro do arco: número gigante em negrito colorido + subtítulo uppercase
            VStack(spacing: 4) {
                Text(formattedDelta)
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .tracking(-1.8)
                    .foregroundStyle(accent)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .contentTransition(.numericText())

                Text(subtitleUppercase)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1.3)
                    .foregroundStyle(theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .offset(y: 6)
        }
        .frame(width: arcDiameter, height: arcDiameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Diferença da Idade Biológica: \(formattedDelta) \(subtitleUppercase)")
    }
}
