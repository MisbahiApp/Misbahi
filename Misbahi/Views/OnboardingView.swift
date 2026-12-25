import SwiftUI

struct OnboardingView: View {
    @AppStorage(AppModel.Setting.didOnboard) private var didOnboard = false
    @State private var isAsking = false

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                OpeningWords().padding(.top, 32)
                BeadRing(lit: 21, beads: 33).frame(width: 220, height: 220)
                Text("سبّح، وأنا أعد لك").font(Theme.naskh(36, relativeTo: .largeTitle)).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
                PalettePicker()
                Text("قل الذكر بصوتك أثناء الطبخ أو المشي، والعدد يزيد بدون لمس الجوال. وعند الهدف يوصلك تنبيه.")
                    .foregroundStyle(Theme.soft)
                    .multilineTextAlignment(.center)
                Text("عشان أسمعك أحتاج المايك والتعرّف على الكلام. ما نحفظ صوتك ولا يوصلنا.")
                    .font(.footnote)
                    .foregroundStyle(Theme.soft)
                    .multilineTextAlignment(.center)
                Button("متابعة") {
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
        .background(Theme.backdrop.ignoresSafeArea())
    }
}
