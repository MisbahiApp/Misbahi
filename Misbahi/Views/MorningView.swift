import SwiftUI
import UIKit

/// Shown once each morning: three calm breaths with «يا رب» and «يا الله», then the name of the day.
struct MorningView: View {
    static let enabledKey = "morningBreath"
    static var credit: String { L("مرجع فقرة التنفس: كوتش تهاني الطه", "Breathing exercise: Coach Tahani Al Taha") }
    static let lastShownKey = "morningLastShown"

    /// True the first time the app is opened between 4 and 11 in the morning.
    static func isDue(now: Date = Date(), defaults: UserDefaults = .standard) -> Bool {
        #if DEBUG
        if defaults.bool(forKey: "showMorning"), defaults.string(forKey: lastShownKey) != Store.dayKey(now) { return true } // for screenshots
        #endif
        let hour = Calendar.current.component(.hour, from: now)
        return defaults.bool(forKey: enabledKey) && (4..<11).contains(hour) && defaults.string(forKey: lastShownKey) != Store.dayKey(now)
    }

    let name: DivineName?
    /// Called with the name's dhikr when the user wants to repeat it by voice.
    let count: (Dhikr) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var isDone = false
    private let plan = BreathingPlan()

    init(name: DivineName?, count: @escaping (Dhikr) -> Void) {
        self.name = name
        self.count = count
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button(isDone ? L("إغلاق", "Close") : L("تخطي", "Skip")) { dismiss() }.buttonStyle(OutlineButton())
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            if isDone { nameOfTheDay } else { breathing }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.backdrop.ignoresSafeArea())
        .onAppear {
            start = Date()
            UserDefaults.standard.set(Store.dayKey(Date()), forKey: Self.lastShownKey)
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    // MARK: Breathing

    private var breathing: some View {
        TimelineView(.animation) { context in
            let elapsed = max(0, context.date.timeIntervalSince(start))
            let moment = plan.moment(at: elapsed)
            VStack(spacing: 26) {
                Spacer(minLength: 0)
                Text(title(moment)).font(Theme.heading(34, relativeTo: .largeTitle)).foregroundStyle(Theme.accent)
                circle(moment)
                roundMarks(moment)
                Text(L("تنفّس براحتك، وإذا حسّيت بدوخة ارجع لنفَسك الطبيعي.", "Breathe comfortably. If you feel dizzy, return to your normal breathing."))
                    .font(.footnote)
                    .foregroundStyle(Theme.soft)
                    .multilineTextAlignment(.center)
                Text(Self.credit).font(.footnote.weight(.medium)).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
                Spacer(minLength: 0)
            }
            .padding(20)
            .onChange(of: plan.step(at: elapsed)) { _, step in
                if step >= plan.rounds * BreathingPlan.Phase.allCases.count {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    withAnimation(.easeInOut(duration: 0.5)) { isDone = true }
                } else {
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                }
            }
        }
    }

    private func title(_ moment: BreathingPlan.Moment) -> String {
        switch moment {
        case .getReady: return L("صباحك ذكر وطمأنينة", "A morning of remembrance and calm")
        case .breathing(_, let phase, _, _): return phase.title
        case .finished: return L("تقبّل الله", "May Allah accept")
        }
    }

    /// How full the breath is, 0 to 1.
    private func fullness(_ moment: BreathingPlan.Moment) -> Double {
        guard case .breathing(_, let phase, _, let progress) = moment else { return 0 }
        let eased = progress * progress * (3 - 2 * progress)
        switch phase {
        case .inhale: return eased
        case .hold: return 1
        case .exhale: return 1 - eased
        }
    }

    private func circle(_ moment: BreathingPlan.Moment) -> some View {
        let full = fullness(moment)
        let scale = reduceMotion ? 0.85 : 0.6 + 0.4 * full
        var words = L("استعد", "Get ready")
        var second = ""
        if case .breathing(_, let phase, let s, _) = moment {
            words = phase.words
            second = s.digits
        }
        return ZStack {
            BeadRing(lit: Int((full * 33).rounded()), beads: 33)
            Circle()
                .fill(Theme.bead)
                .scaleEffect(scale)
                .padding(66)
            VStack(spacing: 0) {
                if !words.isEmpty { Text(words).font(Theme.heading(34)) }
                if !second.isEmpty { Text(second).font(.system(size: 40, weight: .semibold, design: .rounded)) }
            }
            .foregroundStyle(Theme.onBead)
        }
        .frame(maxWidth: 350)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("\(title(moment))، \(words)", "\(title(moment)), \(words)"))
    }

    private func roundMarks(_ moment: BreathingPlan.Moment) -> some View {
        var current = -1
        if case .breathing(let round, _, _, _) = moment { current = round }
        return HStack(spacing: 10) {
            ForEach(0..<plan.rounds, id: \.self) { i in
                Capsule().fill(i <= current ? Theme.accent : Theme.beadOff).frame(width: 34, height: 6)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: Name of the day

    private var nameOfTheDay: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text(L("اسم اليوم", "Name of the day")).font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft)
                if let name {
                    NameSummary(name: name)
                    Button(L("التسبيح بـ «\(name.call)»", "Repeat “\(name.callEn)”")) {
                        count(name.dhikr)
                        dismiss()
                    }
                    .buttonStyle(FilledButton())
                }
                Button(L("إلى التطبيق", "Go to the app")) { dismiss() }.buttonStyle(OutlineButton())
            }
            .frame(maxWidth: .infinity)
            .padding(24)
        }
        .transition(.opacity)
    }
}

/// A name with its meaning and what repeating it can awaken in us.
struct NameSummary: View {
    let name: DivineName

    var body: some View {
        VStack(spacing: 18) {
            Text(name.name).font(Theme.naskh(46, relativeTo: .largeTitle)).foregroundStyle(Theme.accent)
            if LanguageStore.shared.isEnglish { Text(name.nameEn).font(.title2.weight(.semibold)).foregroundStyle(Theme.ink) }
            block(L("المعنى", "Meaning"), L(name.meaning, name.meaningEn))
            block(L("عند تكراره بحضور قلب", "When repeated with presence of heart"), L(name.effect, name.effectEn))
            block(L("كيف نعيش به", "Living by it"), L(name.reflection, name.reflectionEn))
        }
        .multilineTextAlignment(.center)
    }

    private func block(_ title: String, _ text: String) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft)
            Text(text).font(.title3).foregroundStyle(Theme.ink)
        }
    }
}
