import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppModel.Setting.listenOnOpen) private var listenOnOpen = true
    @AppStorage(AppModel.Setting.speakAlerts) private var speakAlerts = true
    @AppStorage(AppModel.Setting.speakEvery) private var speakEvery = AppModel.Setting.defaultSpeakEvery
    @AppStorage(AppModel.Setting.haptics) private var haptics = true
    @AppStorage(DailyReminder.enabledKey) private var dailyVerse = false
    @AppStorage(DailyReminder.minutesKey) private var dailyMinutes = DailyReminder.defaultMinutes
    @AppStorage(MorningView.enabledKey) private var morningBreath = true
    @State private var notificationsDenied = false
    @AppStorage(AppModel.Setting.onDeviceOnly) private var onDeviceOnly = false

    private var dailyTime: Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: dailyMinutes / 60, minute: dailyMinutes % 60, second: 0, of: Date()) ?? Date() },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                dailyMinutes = (parts.hour ?? 7) * 60 + (parts.minute ?? 0)
                Task { await DailyReminder.refresh() }
            }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(L("اللغة", "Language")) { LanguagePicker() }
                Section(L("الألوان", "Colours")) { PalettePicker().padding(.vertical, 6) }
                Section {
                    Toggle(L("يسمعني أول ما أفتح التطبيق", "Listen as soon as I open the app"), isOn: $listenOnOpen)
                    Toggle(L("تنبيه بالكلام عند الهدف", "Speak when I reach my goal"), isOn: $speakAlerts)
                    Picker(L("قول العدد بصوت عالٍ", "Say the count aloud"), selection: $speakEvery) {
                        Text(L("عند الهدف فقط", "Only at my goal")).tag(0)
                        ForEach([10, 33, 100], id: \.self) { Text(L("كل \($0.digits)", "Every \($0.digits)")).tag($0) }
                    }
                    Toggle(L("اهتزاز خفيف مع كل تسبيحة", "Light vibration with each count"), isOn: $haptics)
                } footer: { Text(L("في أي وقت أثناء العد، قل «كم وصلت؟» ويجاوبك بالصوت. العد يتوقف لحظة كلام التطبيق فقط، عشان ما يعد صوته.", "While counting, say “kam wasalt?” (كم وصلت) to hear where you are. Counting pauses only while the app is speaking, so it doesn't count its own voice.")) }

                Section {
                    Toggle(L("نَفَس الصباح عند أول فتح", "Morning breath on first open"), isOn: $morningBreath)
                } footer: { Text(L("يظهر مرة في اليوم بين ٤ و١١ صباحاً، ويمكن تخطيه.", "Appears once a day between 4 and 11 in the morning. You can skip it.")) }

                Section {
                    Toggle(L("إشعار يومي بالآية", "Daily verse notification"), isOn: $dailyVerse)
                    if dailyVerse { DatePicker(L("الوقت", "Time"), selection: dailyTime, displayedComponents: .hourAndMinute) }
                    if notificationsDenied { Button(L("السماح بالإشعارات من الإعدادات", "Allow notifications in Settings")) { openSystemSettings() } }
                } header: { Text(L("آية كل يوم", "A verse a day")) } footer: { Text(L("آية فيها بشرى أو حكمة، تتغير كل يوم.", "A verse of glad tidings or wisdom, new each day.")) }
                .onChange(of: dailyVerse) { _, isOn in
                    Task {
                        if isOn, await !DailyReminder.requestPermission() {
                            dailyVerse = false
                            notificationsDenied = true
                            return
                        }
                        if isOn { notificationsDenied = false }
                        await DailyReminder.refresh()
                    }
                }

                Section {
                    LabeledContent(L("التعرّف داخل الجوال", "Recognition on this phone"), value: model.listener.supportsOnDevice ? L("متاح", "Available") : L("غير متاح", "Not available"))
                    Toggle(L("بدون إنترنت فقط", "Offline only"), isOn: $onDeviceOnly)
                } header: { Text(L("الخصوصية", "Privacy")) } footer: {
                    Text(L("التطبيق ما يحفظ صوتك ولا يرسله لنا. إذا كان التعرّف داخل الجوال متاحاً يُستخدم دائماً، وإلا يعالج الصوت عند Apple. يمكن تفعيل «بدون إنترنت فقط» لمنع ذلك.", "The app never stores your voice or sends it to us. Recognition runs on your phone when available. Otherwise Apple processes the audio. Turn on “Offline only” to prevent that."))
                }
                Section(L("المراجع", "Credits")) {
                    Text(MorningView.credit)
                    Link(L("نص القرآن: مشروع تنزيل، tanzil.net، برخصة CC BY 3.0", "Quran text: Tanzil Project, tanzil.net, CC BY 3.0"), destination: URL(string: "https://tanzil.net")!)
                    Text(L("الخط العربي: أميري، برخصة SIL OFL", "Arabic typeface: Amiri, under the SIL Open Font License"))
                }
                Section {
                    LabeledContent(L("الإصدار", "Version"), value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                }
            }
            .id(LanguageStore.shared.layoutID)
            .navigationTitle(L("الإعدادات", "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("تم", "Done")) { dismiss() } } }
        }
    }
}
