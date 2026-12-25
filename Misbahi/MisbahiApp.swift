import SwiftUI

@main
struct MisbahiApp: App {
    @State private var model = AppModel()
    @AppStorage(AppModel.Setting.didOnboard) private var didOnboard = false
    @AppStorage(AppModel.Setting.listenOnOpen) private var listenOnOpen = true
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "ar"))
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                model.appBecameActive()
                Task { await DailyReminder.refresh() }
                if didOnboard, listenOnOpen, model.mode == .idle, SpeechListener.hasPermission { model.waitForRequest() }
            case .background:
                // Only an open counting session keeps the microphone on in the background.
                model.stopWaiting()
                model.stopTeaching()
            default: break
            }
        }
    }
}

/// Its own view, so the whole app follows a colour change straight away.
private struct RootView: View {
    @AppStorage(AppModel.Setting.didOnboard) private var didOnboard = false

    var body: some View {
        Group {
            if didOnboard { HomeView() } else { OnboardingView() }
        }
        .preferredColorScheme(Theme.palette.isLight ? .light : .dark)
        .tint(Theme.accent)
    }
}
