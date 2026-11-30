import SwiftUI

struct VitalsTabView: View {
    @Bindable var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            submodePicker

            switch appState.vitalsSubmode {
            case .calculations:
                VitalsCalculationsView(appState: appState)
            case .rawAudit:
                RawMetricsAuditView(appState: appState)
            }
        }
    }

    private var submodePicker: some View {
        HStack(spacing: Theme.Spacing.xs) {
            ForEach(VitalsSubmode.allCases) { mode in
                let isSelected = appState.vitalsSubmode == mode
                Button {
                    appState.vitalsSubmode = mode
                } label: {
                    Text(mode.title)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(
                            isSelected ? Theme.Colors.onAccent : Theme.Colors.textSecondary
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Theme.Spacing.xs)
                        .background(
                            isSelected ? Theme.Colors.accent : Theme.Colors.surface
                        )
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    isSelected ? Theme.Colors.accent : Theme.Colors.border,
                                    lineWidth: Theme.Sizes.borderWidth
                                )
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}
