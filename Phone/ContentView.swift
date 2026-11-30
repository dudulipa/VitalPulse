import HealthKit
import SwiftUI
import UIKit

@MainActor
final class DiagnosticsViewModel: ObservableObject {
    @Published private(set) var isUsingMock: Bool
    @Published private(set) var authResult: HealthAuthResult?
    @Published private(set) var stepsResult: StepsReadResult?
    @Published private(set) var persistenceSnapshot: PersistenceSnapshot
    @Published private(set) var isBusy: Bool = false

    private let persistence: AppPersistence
    private let healthKitSource: HealthKitDataSource
    private let mockSource: MockDataSource

    init(persistence: AppPersistence, initialUseMock: Bool) {
        self.persistence = persistence
        self.healthKitSource = HealthKitDataSource()
        self.mockSource = MockDataSource()
        self.isUsingMock = initialUseMock
        self.persistenceSnapshot = persistence.snapshot()
    }

    private var activeSource: any HealthDataSource {
        isUsingMock ? mockSource : healthKitSource
    }

    var modeLabel: String {
        activeSource.isMock ? "Mock" : "Real / HealthKit"
    }

    func requestAuthorization() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }

        let source = activeSource
        authResult = await source.requestAuthorization()
    }

    func fetchTodaySteps() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }

        let source = activeSource
        stepsResult = await source.fetchTodaySteps()
    }

    func toggleMode() {
        isUsingMock.toggle()
        authResult = nil
        stepsResult = nil
    }

    func recordManualCheck() {
        persistenceSnapshot = persistence.recordManualCheck()
    }
}

struct ContentView: View {
    @StateObject private var viewModel: DiagnosticsViewModel
    @ScaledMetric(relativeTo: .largeTitle) private var stepsFontSize: CGFloat = 52

    @MainActor
    init(persistence: AppPersistence, initialUseMock: Bool) {
        _viewModel = StateObject(
            wrappedValue: DiagnosticsViewModel(
                persistence: persistence,
                initialUseMock: initialUseMock
            )
        )
    }

    private var actionColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 220), spacing: 12)]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    heroCard
                    actionsSection
                    diagnosticsCard
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("VitalPulse")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 8) {
                    Text("Passos de Hoje")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    modeBadge
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Passos de Hoje")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    modeBadge
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 10) {
                if let stepsResult = viewModel.stepsResult {
                    Text(stepsResult.steps, format: .number)
                        .font(.system(size: stepsFontSize, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .contentTransition(.numericText())
                    Text("passos")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                } else {
                    Text("—")
                        .font(.system(size: stepsFontSize, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                if viewModel.isBusy {
                    ProgressView()
                        .accessibilityLabel("Consultando dados")
                }
            }

            if let stepsResult = viewModel.stepsResult {
                Text("Fonte: \(stepsResult.sourceLabel)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                Text("Toque em \"2. Ler Passos de Hoje\" para executar a consulta.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Divider()

            Label {
                Text("Compare este número com o app Saúde. Se o Saúde negou a leitura, o iOS devolve 0 sem erro.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "info.circle.fill")
                    .foregroundStyle(.orange)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var modeBadge: some View {
        Text(viewModel.modeLabel)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(viewModel.isUsingMock ? Color.purple.opacity(0.18) : Color.green.opacity(0.18))
            .foregroundStyle(viewModel.isUsingMock ? Color.purple : Color.green)
            .clipShape(Capsule())
    }

    private var actionsSection: some View {
        LazyVGrid(columns: actionColumns, spacing: 12) {
            Button {
                Task {
                    await viewModel.requestAuthorization()
                }
            } label: {
                actionButtonLabel(
                    title: "1. Pedir Permissão Saúde",
                    systemImage: "heart.text.square.fill"
                )
            }
            .buttonStyle(.borderedProminent)
            .tint(.pink)
            .disabled(viewModel.isBusy)

            Button {
                Task {
                    await viewModel.fetchTodaySteps()
                }
            } label: {
                actionButtonLabel(
                    title: "2. Ler Passos de Hoje",
                    systemImage: "figure.walk"
                )
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
            .disabled(viewModel.isBusy)

            Button {
                viewModel.toggleMode()
            } label: {
                actionButtonLabel(
                    title: "Alternar Real / Mock",
                    systemImage: "arrow.triangle.2.circlepath"
                )
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.isBusy)

            Button {
                viewModel.recordManualCheck()
            } label: {
                actionButtonLabel(
                    title: "Gravar Teste Local",
                    systemImage: "externaldrive.badge.checkmark"
                )
            }
            .buttonStyle(.bordered)
        }
    }

    private func actionButtonLabel(title: String, systemImage: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
            Text(title)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .font(.subheadline.weight(.semibold))
        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
        .padding(.vertical, 4)
    }

    private var diagnosticsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Painel de Diagnóstico")
                .font(.headline)

            diagnosticRow(title: "Etapa", value: "Fase A0 (iPhone-only + HealthKit)")
            diagnosticRow(title: "Bundle ID", value: Bundle.main.bundleIdentifier ?? "Indisponível")
            diagnosticRow(title: "Versão do iOS", value: ProcessInfo.processInfo.operatingSystemVersionString)
            diagnosticRow(
                title: "HKHealthStore.isHealthDataAvailable()",
                value: HKHealthStore.isHealthDataAvailable() ? "true (Disponível)" : "false (Indisponível)"
            )

            Divider()

            Text("requestAuthorization")
                .font(.subheadline.weight(.semibold))

            if let auth = viewModel.authResult {
                diagnosticRow(
                    title: "Status",
                    value: auth.requestSucceeded ? "Sucesso" : "Falha"
                )
                diagnosticRow(
                    title: "Disponível na chamada",
                    value: auth.isHealthDataAvailable ? "true" : "false"
                )
                diagnosticRow(
                    title: "Horário",
                    value: Self.formatDateTime(auth.timestamp)
                )
                diagnosticRow(
                    title: "Erro / Código",
                    value: auth.errorDescription ?? "Nenhum erro"
                )
            } else {
                Text("Ainda não solicitado nesta sessão.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Divider()

            Text("fetchTodaySteps")
                .font(.subheadline.weight(.semibold))

            if let steps = viewModel.stepsResult {
                diagnosticRow(
                    title: "Passos retornados",
                    value: "\(steps.steps)"
                )
                diagnosticRow(
                    title: "Intervalo consultado",
                    value: "\(Self.formatDateTime(steps.startDate)) → \(Self.formatDateTime(steps.endDate))"
                )
                diagnosticRow(
                    title: "Origem",
                    value: steps.sourceLabel
                )
                diagnosticRow(
                    title: "Erro exato",
                    value: steps.errorDescription ?? "Nenhum erro"
                )
            } else {
                Text("Ainda não consultado nesta sessão.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Divider()

            Text("Persistência Local (UserDefaults)")
                .font(.subheadline.weight(.semibold))

            diagnosticRow(
                title: "firstLaunchDate",
                value: Self.formatDateTime(viewModel.persistenceSnapshot.firstLaunchDate)
            )
            diagnosticRow(
                title: "launchCount",
                value: "\(viewModel.persistenceSnapshot.launchCount)"
            )
            diagnosticRow(
                title: "lastManualCheckDate",
                value: viewModel.persistenceSnapshot.lastManualCheckDate.map(Self.formatDateTime) ?? "Nunca gravado"
            )

            Divider()

            Label {
                Text("Se o app fechar ao abrir, veja Ajustes > Privacidade e Segurança > Análise e Melhorias > Dados de Análise.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.yellow)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func diagnosticRow(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.footnote.monospaced())
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private static func formatDateTime(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle(date: .numeric, time: .standard)
        )
    }
}
