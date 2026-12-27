import SwiftUI

/// Add or edit a dhikr. It can be dictated, and the app can learn how it hears the user say it.
struct EditorView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Dhikr
    @State private var text: String
    @State private var goal = ""
    @State private var recording: Recording?
    @State private var latest = ""

    private enum Recording { case text, voice }

    init(dhikr: Dhikr) {
        _draft = State(initialValue: dhikr)
        _text = State(initialValue: dhikr.steps[0].text)
    }

    private var isValid: Bool { ArabicText.compact(text).count >= 3 }

    var body: some View {
        NavigationStack {
            Form {
                Section(L("الذكر", "Dhikr")) {
                    TextField(L("كتابة الذكر أو قوله بالصوت", "Type it in Arabic, or say it"), text: $text, axis: .vertical).font(Theme.naskh(22)).lineLimit(2...6)
                    Button(recording == .text ? L("تم", "Done") : L("إدخال بالصوت", "Say it"), systemImage: recording == .text ? "checkmark" : "mic") {
                        toggle(.text)
                    }
                }
                Section {
                    TextField(L("مثلاً ١٠٠", "For example 100"), text: $goal).keyboardType(.numberPad)
                } header: { Text(L("التنبيه عند", "Alert me at")) } footer: { Text(L("يُترك فارغاً لو بدون هدف.", "Leave empty for no goal.")) }

                Section {
                    ForEach(draft.voiceVariants, id: \.self) { Text($0) }
                        .onDelete { draft.voiceVariants.remove(atOffsets: $0) }
                    if recording == .voice, !latest.isEmpty { Text(latest).foregroundStyle(.secondary) }
                    Button(recording == .voice ? L("حفظ النطق", "Save my pronunciation") : L("تدريب على صوتي", "Train on my voice"), systemImage: "waveform") { toggle(.voice) }
                        .disabled(!isValid)
                } header: { Text(L("تدريب الصوت", "Voice training")) } footer: {
                    Text(L("إذا كان العد يفوّت بعض المرات، قل الذكر مرة واحدة هنا بطريقتك المعتادة، ويصير التطبيق يعرفه.", "If some repetitions are missed, say the dhikr once here in your usual way, and the app will recognise it."))
                }
            }
            .navigationTitle(text.isEmpty ? L("ذكر جديد", "New dhikr") : L("تعديل الذكر", "Edit dhikr"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("إلغاء", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(L("حفظ", "Save"), action: save).disabled(!isValid) }
            }
            .onAppear { goal = model.store.target(for: draft).map { String($0) } ?? "" }
            .onChange(of: text) { draft.voiceVariants = [] } // learned for the old wording
            .onDisappear { model.stopTeaching() }
        }
    }

    private func toggle(_ kind: Recording) {
        if recording != nil {
            let finished = recording
            model.stopTeaching()
            recording = nil
            if finished == .voice { keepVariant() }
            latest = ""
            return
        }
        latest = ""
        model.startTeaching { heard in
            if kind == .text { text = heard } else { latest = heard }
        }
        if model.mode == .teaching { recording = kind }
    }

    private func keepVariant() {
        let heard = ArabicText.compact(latest)
        let phrase = ArabicText.compact(text)
        // Reject silence, fragments and more than one repetition: they would corrupt the count.
        guard heard.count >= 4, Double(heard.count) > Double(phrase.count) * 0.6, Double(heard.count) < Double(phrase.count) * 1.5,
              heard != phrase, !draft.voiceVariants.contains(latest) else { return }
        draft.voiceVariants.append(latest)
    }

    private func save() {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        draft.title = clean
        draft.steps = [DhikrStep(text: clean, target: nil)]
        model.store.upsert(draft)
        model.store.setTarget(Int(ArabicText.normalize(goal)).flatMap { $0 > 0 ? min($0, 99_999) : nil }, for: draft)
        dismiss()
    }
}
