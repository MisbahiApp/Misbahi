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
                Section("الذكر") {
                    TextField("كتابة الذكر أو قوله بالصوت", text: $text, axis: .vertical).font(Theme.naskh(22)).lineLimit(2...6)
                    Button(recording == .text ? "تم" : "إدخال بالصوت", systemImage: recording == .text ? "checkmark" : "mic") {
                        toggle(.text)
                    }
                }
                Section {
                    TextField("مثلاً ١٠٠", text: $goal).keyboardType(.numberPad)
                } header: { Text("التنبيه عند") } footer: { Text("يُترك فارغاً لو بدون هدف.") }

                Section {
                    ForEach(draft.voiceVariants, id: \.self) { Text($0) }
                        .onDelete { draft.voiceVariants.remove(atOffsets: $0) }
                    if recording == .voice, !latest.isEmpty { Text(latest).foregroundStyle(.secondary) }
                    Button(recording == .voice ? "حفظ النطق" : "تدريب على صوتي", systemImage: "waveform") { toggle(.voice) }
                        .disabled(!isValid)
                } header: { Text("تدريب الصوت") } footer: {
                    Text("إذا كان العد يفوّت بعض المرات، قل الذكر مرة واحدة هنا بطريقتك المعتادة، ويصير التطبيق يعرفه.")
                }
            }
            .navigationTitle(text.isEmpty ? "ذكر جديد" : "تعديل الذكر")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("حفظ", action: save).disabled(!isValid) }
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
