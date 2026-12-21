import SwiftUI

/// Sheet opcional dentro da aba `Biology` para calibrar a Idade Biológica com os 9 exames
/// laboratoriais de rotina da fórmula Levine PhenoAge (2018), com conversão automática de
/// unidades brasileiras padrão e guardrails regulatórios (`idade >= 20`, `PCR > 10 mg/L`).
struct PhenoAgeCalibrationSheetView: View {
    @Bindable var appState: AppState
    let chronologicalAgeYears: Double

    @Environment(\.dismiss) private var dismiss
    @Environment(\.vitalTheme) private var theme

    @State private var albuminText: String
    @State private var creatinineText: String
    @State private var glucoseText: String
    @State private var crpText: String
    @State private var lymphocyteText: String
    @State private var mcvText: String
    @State private var rdwText: String
    @State private var alpText: String
    @State private var wbcText: String
    @State private var examDate: Date

    init(appState: AppState, chronologicalAgeYears: Double) {
        self.appState = appState
        self.chronologicalAgeYears = chronologicalAgeYears
        let existing = appState.phenoAgeLabInput
        _albuminText = State(initialValue: Self.fmt(existing?.albuminGdL, digits: 1))
        _creatinineText = State(initialValue: Self.fmt(existing?.creatinineMgDL, digits: 2))
        _glucoseText = State(initialValue: Self.fmt(existing?.fastingGlucoseMgDL, digits: 0))
        _crpText = State(initialValue: Self.fmt(existing?.crpMgL, digits: 1))
        _lymphocyteText = State(initialValue: Self.fmt(existing?.lymphocytePercent, digits: 1))
        _mcvText = State(initialValue: Self.fmt(existing?.mcvFL, digits: 1))
        _rdwText = State(initialValue: Self.fmt(existing?.rdwPercent, digits: 1))
        _alpText = State(initialValue: Self.fmt(existing?.alkalinePhosphataseUL, digits: 0))
        _wbcText = State(initialValue: Self.fmt(existing?.wbcCellsPerMm3, digits: 0))
        _examDate = State(initialValue: existing?.examDate ?? Date())
    }

    private var isEligibleByAge: Bool {
        chronologicalAgeYears >= PhenoAgeLabInput.minimumAgeYears
    }

    private var parsedInput: PhenoAgeLabInput? {
        guard let alb = parseDouble(albuminText), alb > 1, alb < 10,
              let creat = parseDouble(creatinineText), creat > 0.1, creat < 15,
              let gluc = parseDouble(glucoseText), gluc > 30, gluc < 500,
              let crp = parseDouble(crpText), crp >= 0.01, crp < 300,
              let lymph = parseDouble(lymphocyteText), lymph > 1, lymph < 95,
              let mcv = parseDouble(mcvText), mcv > 50, mcv < 140,
              let rdw = parseDouble(rdwText), rdw > 8, rdw < 30,
              let alp = parseDouble(alpText), alp > 10, alp < 600,
              let wbc = parseDouble(wbcText), wbc > 500, wbc < 50000 else {
            return nil
        }
        return PhenoAgeLabInput(
            albuminGdL: alb,
            creatinineMgDL: creat,
            fastingGlucoseMgDL: gluc,
            crpMgL: crp,
            lymphocytePercent: lymph,
            mcvFL: mcv,
            rdwPercent: rdw,
            alkalinePhosphataseUL: alp,
            wbcCellsPerMm3: wbc,
            examDate: examDate
        )
    }

    private var liveEvaluation: PhenoAgeEvaluation? {
        guard let input = parsedInput else { return nil }
        return BiologicalAgeEngine.evaluateLevinePhenoAge(
            input: input,
            chronologicalAgeYears: chronologicalAgeYears
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    introCard

                    if !isEligibleByAge {
                        ageRestrictionCard
                    } else {
                        if let eval = liveEvaluation {
                            livePreviewCard(eval)
                        }

                        if let input = parsedInput, input.isAcuteCRPFlagged {
                            acuteCRPWarningBanner(crpMgL: input.crpMgL)
                        }

                        labInputsCard
                        actionsSection
                    }

                    Text(BiologicalAgeEngine.wellnessDisclaimer)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                        .padding(.horizontal, Theme.Spacing.xs)
                }
                .padding(Theme.Spacing.md)
            }
            .background(theme.background.ignoresSafeArea())
            .navigationTitle("Calibração PhenoAge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    SheetCloseButton { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
    }

    private var introCard: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.sm) {
            Image(systemName: "flask.fill")
                .font(Theme.Typography.title)
                .foregroundStyle(theme.biologyYoungEnd)

            VStack(alignment: .leading, spacing: 4) {
                Text("Levine PhenoAge (2018) — Opcional")
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(theme.textPrimary)
                Text("Insira seus 9 exames laboratoriais exatamente nas unidades padrão de laudos brasileiros. O VitalPulse converte automaticamente para as unidades científicas da equação.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .vitalCard()
    }

    private var ageRestrictionCard: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.sm) {
            Image(systemName: "exclamationmark.shield.fill")
                .font(Theme.Typography.title)
                .foregroundStyle(theme.warningForeground)

            VStack(alignment: .leading, spacing: 4) {
                Text("Disponível apenas a partir de 20 anos")
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(theme.textPrimary)
                Text("O modelo Levine PhenoAge foi calibrado em adultos com 20 anos ou mais. Sua idade configurada atual é \(DecimalFormat.string(chronologicalAgeYears, digits: 0)) anos.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
            }
        }
        .vitalCard(.tinted(theme.warningForeground))
    }

    private func livePreviewCard(_ eval: PhenoAgeEvaluation) -> some View {
        let ageVal = eval.phenoAgeYears ?? chronologicalAgeYears
        let delta = eval.deltaYears ?? 0
        let accent = theme.biologyAccentColor(for: delta)

        return HStack(spacing: Theme.Spacing.md) {
            VStack(alignment: .leading, spacing: 3) {
                Text("PhenoAge estimada")
                    .vitalFont(.microBold)
                    .foregroundStyle(theme.textSecondary)

                Text("\(DecimalFormat.string(ageVal, digits: 1)) anos")
                    .vitalFont(.metricHero)
                    .foregroundStyle(accent)
                    .monospacedDigit()
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 3) {
                Text("Diferença")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)

                let sign = delta > 0 ? "+" : ""
                Text("\(sign)\(DecimalFormat.string(delta, digits: 1)) anos")
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(accent)
                    .monospacedDigit()
            }
        }
        .vitalCard(.tinted(accent))
    }

    private func acuteCRPWarningBanner(crpMgL: Double) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(theme.warningForeground)
            Text("Atenção: PCR-us em \(DecimalFormat.string(crpMgL, digits: 1)) mg/L (> 10 mg/L) costuma refletir infecção ou inflamação aguda recente. Recomendamos aguardar nova coleta em repouso antes de interpretar a PhenoAge.")
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.warningForeground)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.warningSoft, in: RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous))
    }

    private var labInputsCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Exames de Rotina (Laudo Brasileiro)")
                .vitalFont(.sectionHeader)
                .foregroundStyle(theme.textPrimary)

            labRow(
                title: "Albumina",
                unit: "g/dL",
                conversionHint: parseDouble(albuminText).map { "→ \(DecimalFormat.string($0 * 10.0, digits: 1)) g/L" },
                text: $albuminText
            )
            labRow(
                title: "Creatinina",
                unit: "mg/dL",
                conversionHint: parseDouble(creatinineText).map { "→ \(DecimalFormat.string($0 * 88.4, digits: 1)) µmol/L" },
                text: $creatinineText
            )
            labRow(
                title: "Glicose (jejum)",
                unit: "mg/dL",
                conversionHint: parseDouble(glucoseText).map { "→ \(DecimalFormat.string($0 / 18.018, digits: 2)) mmol/L" },
                text: $glucoseText
            )
            labRow(
                title: "PCR-us",
                unit: "mg/L",
                conversionHint: parseDouble(crpText).map { "→ \(DecimalFormat.string($0 / 10.0, digits: 3)) mg/dL" },
                text: $crpText
            )
            labRow(title: "Linfócitos", unit: "%", conversionHint: nil, text: $lymphocyteText)
            labRow(title: "VCM", unit: "fL", conversionHint: nil, text: $mcvText)
            labRow(title: "RDW-CV", unit: "%", conversionHint: nil, text: $rdwText)
            labRow(title: "Fosfatase Alcalina", unit: "U/L", conversionHint: nil, text: $alpText)
            labRow(
                title: "Leucócitos",
                unit: "cél/mm³",
                conversionHint: parseDouble(wbcText).map { "→ \(DecimalFormat.string($0 / 1000.0, digits: 2)) ×10³/µL" },
                text: $wbcText
            )

            DatePicker("Data da coleta", selection: $examDate, in: ...Date(), displayedComponents: .date)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(theme.textPrimary)
                .padding(.top, Theme.Spacing.xs)
        }
        .vitalCard()
    }

    private func labRow(
        title: String,
        unit: String,
        conversionHint: String?,
        text: Binding<String>
    ) -> some View {
        HStack(spacing: Theme.Spacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textPrimary)
                if let conversionHint {
                    Text(conversionHint)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(theme.accent)
                        .monospacedDigit()
                }
            }

            Spacer(minLength: Theme.Spacing.xs)

            HStack(spacing: 6) {
                TextField("--", text: text)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(Theme.Typography.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
                    .frame(width: 72)
                    .vitalInsetRow(bordered: true)
                    .accessibilityLabel("\(title), em \(unit)")

                Text(unit)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .frame(width: 52, alignment: .leading)
            }
        }
    }

    private var actionsSection: some View {
        VStack(spacing: Theme.Spacing.xs) {
            Button {
                if let valid = parsedInput {
                    appState.phenoAgeLabInput = valid
                    dismiss()
                }
            } label: {
                Text("Salvar Calibração PhenoAge")
                    .vitalFont(.sectionHeader)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.Spacing.xs)
            }
            .vitalGlassButtonStyle(prominent: true)
            .tint(theme.accent)
            .disabled(parsedInput == nil)

            if parsedInput == nil {
                Text("Preencha os 9 exames com valores plausíveis para calcular.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
            }

            if appState.phenoAgeLabInput != nil {
                Button(role: .destructive) {
                    appState.phenoAgeLabInput = nil
                    dismiss()
                } label: {
                    Text("Remover Calibração de Exames")
                        .font(Theme.Typography.subheadline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Theme.Spacing.xs)
                }
                .vitalGlassButtonStyle()
            }
        }
    }

    private func parseDouble(_ raw: String) -> Double? {
        let normalized = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        return Double(normalized)
    }

    /// Sem exame salvo o campo começa vazio: um valor de exemplo viraria "o seu exame" ao tocar em Salvar.
    private static func fmt(_ val: Double?, digits: Int) -> String {
        guard let val else { return "" }
        return String(format: "%.\(digits)f", val).replacingOccurrences(of: ".", with: ",")
    }
}
