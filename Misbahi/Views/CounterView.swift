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
        .alert("التنبيه عند", isPresented: $askingGoal) {
            TextField("رقم", text: $goalText).keyboardType(.numberPad)
            Button("تم") {
                if let n = Int(ArabicText.normalize(goalText)), n > 0 { model.setTarget(min(n, 99_999)) }
            }
            Button("إلغاء", role: .cancel) {}
        }
    }

    private var topBar: some View {
        HStack {
            Button("رجوع") { model.close() }.buttonStyle(OutlineButton())
            Spacer()
            HStack(spacing: 8) {
                Circle().fill(isLive ? Theme.accent : Theme.line).frame(width: 10, height: 10)
                Text(isLive ? "أسمعك" : "متوقف").font(.subheadline)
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
                    Text(shownCount.arabic)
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
        .accessibilityLabel("العدد \(shownCount)، \(goalLine)")
        .accessibilityHint("اضغط للعد باللمس")
    }

    private var goalLine: String {
        if model.state.isFinished { return "تقبّل الله" }
        guard let goal else { return "بدون هدف" }
        let reached = model.dhikr?.isSequence == false && model.state.total >= goal
        return "من \(goal.arabic)" + (reached ? " · اكتمل" : "")
    }

    private var phrase: some View {
        let text: String = {
            guard let dhikr = model.dhikr else { return "" }
            return model.state.isFinished ? dhikr.title : dhikr.steps[model.state.stage].text
        }()
        return Text(text)
            .font(Theme.naskh(text.count > 34 ? 25 : 32, relativeTo: .title))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func stagesBar(_ dhikr: Dhikr) -> some View {
        HStack(spacing: 8) {
            ForEach(Array(dhikr.steps.enumerated()), id: \.offset) { i, step in
                let done = model.state.isFinished || i < model.state.stage
                let current = !done && i == model.state.stage
                VStack(spacing: 6) {
                    Capsule().fill(done ? Theme.bead : current ? Theme.accent : Theme.beadOff).frame(height: 4)
                    Text("\(step.text) \((step.target ?? 0).arabic)")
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
            Text("التنبيه عند").font(.footnote).foregroundStyle(Theme.soft)
            HStack(spacing: 8) {
                ForEach(presets, id: \.self) { n in
                    chip(n.arabic, selected: model.target == n) { model.setTarget(model.target == n ? nil : n) }
                }
                chip(isOther ? (model.target ?? 0).arabic : "رقم آخر", selected: isOther) {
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
        case .noPermission: return "المايك غير مسموح. العد باللمس متاح، والسماح به من الإعدادات."
        case .noConnection: return "ما أقدر أسمع الآن. تأكد من الإنترنت ومن تفعيل الإملاء في إعدادات لوحة المفاتيح. أحاول مرة ثانية…"
        case .unavailable: return "التعرّف على الصوت غير متاح. العد باللمس متاح."
        case .interrupted: return "وقف الاستماع بسبب مكالمة أو تطبيق آخر، ويرجع بعدها."
        case .idle: return "اضغط «متابعة بالصوت» أو عدّ باللمس."
        case .listening: return model.heard.isEmpty ? "سبّح بصوتك، وأنا أعد لك" : "سمعت: \(model.heard)"
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            if model.state.isFinished {
                Button("من جديد") { model.reset() }.buttonStyle(FilledButton())
            } else {
                Button(model.isListening ? "إيقاف" : "متابعة بالصوت") { model.togglePause() }.buttonStyle(FilledButton())
                HStack(spacing: 10) {
                    Button("ناقص واحد") { model.adjust(-1) }.buttonStyle(OutlineButton())
                    Button("من جديد") { model.reset() }.buttonStyle(OutlineButton())
                }
            }
        }
    }
}
