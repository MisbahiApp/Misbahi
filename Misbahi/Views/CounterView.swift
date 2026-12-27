import SwiftUI

struct CounterView: View {
    @Environment(AppModel.self) private var model
    @State private var askingGoal = false
    @State private var goalText = ""

    private var goal: Int? {
        guard let dhikr = model.dhikr else { return nil }
        return dhikr.isSequence ? dhikr.steps[model.state.stage].target : model.target
    }
    private var shownCount: Int {
        guard let dhikr = model.dhikr, dhikr.isSequence else { return model.state.total }
        return model.state.isFinished ? model.state.total : model.state.count
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                topBar
                ring
                phrase
                if let dhikr = model.dhikr {
                    if dhikr.isSequence { stagesBar(dhikr) } else { goalPicker }
                }
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(Theme.soft)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: 40)
                controls
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.backdrop.ignoresSafeArea())
        .alert(L("التنبيه عند", "Alert me at"), isPresented: $askingGoal) {
            TextField(L("رقم", "Number"), text: $goalText).keyboardType(.numberPad)
            Button(L("تم", "Done")) {
                if let n = Int(ArabicText.normalize(goalText)), n > 0 { model.setTarget(min(n, 99_999)) }
            }
            Button(L("إلغاء", "Cancel"), role: .cancel) {}
        }
    }

    private var topBar: some View {
        HStack {
            Button(L("رجوع", "Back")) { model.close() }.buttonStyle(OutlineButton())
            Spacer()
            HStack(spacing: 8) {
                Circle().fill(isLive ? Theme.accent : Theme.line).frame(width: 10, height: 10)
                Text(isLive ? L("أسمعك", "Listening") : L("متوقف", "Paused")).font(.subheadline)
            }
            .accessibilityElement(children: .combine)
        }
        .padding(.top, 8)
    }

    private var isLive: Bool { model.isListening && model.listener.status == .listening }

    private var ring: some View {
        let layout = BeadRing.layout(count: model.dhikr?.isSequence == true ? model.state.count : model.state.total,
                                     goal: goal, finished: model.state.isFinished)
        return Button { model.adjust(1) } label: {
            ZStack {
                BeadRing(lit: layout.lit, beads: layout.beads)
                VStack(spacing: 2) {
                    Text(shownCount.digits)
                        .font(.system(size: 112, weight: .semibold, design: .rounded))
                        .minimumScaleFactor(0.4)
                        .lineLimit(1)
                        .contentTransition(.numericText())
                        .animation(.snappy(duration: 0.2), value: shownCount)
                    Text(goalLine).font(.callout).foregroundStyle(Theme.soft)
                }
                .padding(.horizontal, 70)
                .padding(.bottom, 14)
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("العدد \(shownCount)، \(goalLine)", "Count \(shownCount), \(goalLine)"))
        .accessibilityHint(L("اضغط للعد باللمس", "Tap to count by touch"))
        .accessibilityAction(named: L("قول العدد", "Say the count")) { model.sayCount() }
    }

    private var goalLine: String {
        if model.state.isFinished { return L("تقبّل الله", "May Allah accept") }
        guard let goal else { return L("بدون هدف", "No goal") }
        let reached = model.dhikr?.isSequence == false && model.state.total >= goal
        return L("من \(goal.digits)", "of \(goal.digits)") + (reached ? L(" · اكتمل", " · reached") : "")
    }

    private var phrase: some View {
        let text: String = {
            guard let dhikr = model.dhikr else { return "" }
            return model.state.isFinished ? dhikr.displayTitle : dhikr.steps[model.state.stage].text
        }()
        return VStack(spacing: 6) {
            Text(text)
                .font(Theme.naskh(text.count > 34 ? 25 : 32, relativeTo: .title))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            GlossText(text: text, alignment: .center)
        }
    }

    private func stagesBar(_ dhikr: Dhikr) -> some View {
        HStack(spacing: 8) {
            ForEach(Array(dhikr.steps.enumerated()), id: \.offset) { i, step in
                let done = model.state.isFinished || i < model.state.stage
                let current = !done && i == model.state.stage
                VStack(spacing: 6) {
                    Capsule().fill(done ? Theme.bead : current ? Theme.accent : Theme.beadOff).frame(height: 4)
                    Text("\(Gloss.of(step.text)?.sound ?? step.text) \((step.target ?? 0).digits)")
                        .font(.footnote)
                        .foregroundStyle(current ? Theme.ink : Theme.soft)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
    }

    private var goalPicker: some View {
        let presets = [33, 100, 1000]
        let isOther = model.target.map { !presets.contains($0) } ?? false
        return VStack(spacing: 8) {
            Text(L("التنبيه عند", "Alert me at")).font(.footnote).foregroundStyle(Theme.soft)
            HStack(spacing: 8) {
                ForEach(presets, id: \.self) { n in
                    chip(n.digits, selected: model.target == n) { model.setTarget(model.target == n ? nil : n) }
                }
                chip(isOther ? (model.target ?? 0).digits : L("رقم آخر", "Other"), selected: isOther) {
                    goalText = ""
                    askingGoal = true
                }
            }
        }
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(selected ? .semibold : .regular))
                .foregroundStyle(selected ? Theme.onBead : Theme.ink)
                .padding(.horizontal, 14)
                .frame(minWidth: 54, minHeight: 44)
                .background(selected ? Theme.bead : Theme.surface, in: RoundedRectangle(cornerRadius: 13))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var message: String {
        if model.state.isFinished { return "" }
        switch model.listener.status {
        case .noPermission: return L("المايك غير مسموح. العد باللمس متاح، والسماح به من الإعدادات.", "The microphone is off. You can count by touch, or allow it in Settings.")
        case .noConnection: return L("ما أقدر أسمع الآن. تأكد من الإنترنت ومن تفعيل الإملاء في إعدادات لوحة المفاتيح. أحاول مرة ثانية…", "I can't hear right now. Check your connection, and that Dictation is on in Keyboard settings. Trying again…")
        case .unavailable: return L("التعرّف على الصوت غير متاح. العد باللمس متاح.", "Voice recognition isn't available. You can count by touch.")
        case .interrupted: return L("وقف الاستماع بسبب مكالمة أو تطبيق آخر، ويرجع بعدها.", "Listening paused for a call or another app. It will resume afterwards.")
        case .idle: return L("اضغط «متابعة بالصوت» أو عدّ باللمس.", "Tap “Continue by voice”, or count by touch.")
        case .listening: return model.heard.isEmpty ? L("سبّح بصوتك، وأنا أعد لك", "Say your dhikr, and I'll count") : L("سمعت: \(model.heard)", "Heard: \(model.heard)")
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            if model.state.isFinished {
                Button(L("من جديد", "Start over")) { model.reset() }.buttonStyle(FilledButton())
            } else {
                Button(model.isListening ? L("إيقاف", "Pause") : L("متابعة بالصوت", "Continue by voice")) { model.togglePause() }.buttonStyle(FilledButton())
                HStack(spacing: 10) {
                    Button(L("ناقص واحد", "Minus one")) { model.adjust(-1) }.buttonStyle(OutlineButton())
                    Button(L("من جديد", "Start over")) { model.reset() }.buttonStyle(OutlineButton())
                }
            }
        }
    }
}
