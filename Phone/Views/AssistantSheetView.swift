import SwiftUI

/// Wrapper de compatibilidade preservando `AssistantSheetView` enquanto delega
/// 100% da interface para a tela redesenhada `AssistantChatView`.
struct AssistantSheetView: View {
    @Bindable var appState: AppState
    @Bindable var assistant: HealthAssistant

    var body: some View {
        AssistantChatView(appState: appState, assistant: assistant)
    }
}
