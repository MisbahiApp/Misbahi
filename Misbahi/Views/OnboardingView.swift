import SwiftUI

struct OnboardingView: View {
    @AppStorage(AppModel.Setting.didOnboard) private var didOnboard = false
    @State private var isAsking = false

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                LanguagePicker().frame(maxWidth: 240).padding(.top, 20)
                OpeningWords()
                BeadRing(lit: 21, beads: 33).frame(width: 220, height: 220)
                Text(L("سبّح، وأنا أعد لك", "Say your dhikr. I'll count.")).font(Theme.heading(36, relativeTo: .largeTitle)).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
                PalettePicker()
                Text(L("قل الذكر بصوتك أثناء الطبخ أو المشي، والعدد يزيد بدون لمس الجوال. وعند الهدف يوصلك تنبيه.", "Say your dhikr aloud while you cook or walk, and the count goes up without touching your phone. You'll hear an alert when you reach your goal."))
                    .foregroundStyle(Theme.soft)
                    .multilineTextAlignment(.center)
                Text(L("عشان أسمعك أحتاج المايك والتعرّف على الكلام. ما نحفظ صوتك ولا يوصلنا.", "To hear you, the app needs the microphone and speech recognition. We never store or receive your voice."))
                    .font(.footnote)
                    .foregroundStyle(Theme.soft)
                    .multilineTextAlignment(.center)
                Button(L("متابعة", "Continue")) {
                    isAsking = true
                    Task {
                        _ = await SpeechListener.requestPermission()
                        didOnboard = true
                    }
                }
                .buttonStyle(FilledButton())
                .disabled(isAsking)
            }
            .padding(.horizontal, 28)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .id(LanguageStore.shared.layoutID)
        .background(Theme.backdrop.ignoresSafeArea())
    }
}
