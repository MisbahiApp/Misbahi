import SwiftUI

@main
enum Launcher {
    @MainActor static func main() {
        LanguageStore.shared.matchSystemParts()
        MisbahiApp.main()
    }
}

struct MisbahiApp: App {
    @State private var model = AppModel()
    @AppStorage(AppModel.Setting.didOnboard) private var didOnboard = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                model.appBecameActive()
                Task {
                    await DailyReminder.refresh()
                    await model.wird.refreshReminders()
                }
                if didOnboard { model.listenIfWanted() }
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
        .appStyle()
        #if DEBUG
        .task { // for screenshots: change the language while the app is open
            guard UserDefaults.standard.bool(forKey: "switchLanguage") else { return }
            try? await Task.sleep(for: .seconds(4))
            LanguageStore.shared.choose(english: !LanguageStore.shared.isEnglish)
        }
        #endif
    }
}
