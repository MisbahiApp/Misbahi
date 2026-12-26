import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppModel.Setting.listenOnOpen) private var listenOnOpen = true
    @AppStorage(AppModel.Setting.speakAlerts) private var speakAlerts = true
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
                Section("الألوان") { PalettePicker().padding(.vertical, 6) }
                Section {
                    Toggle("يسمعني أول ما أفتح التطبيق", isOn: $listenOnOpen)
                    Toggle("تنبيه بالكلام عند الهدف", isOn: $speakAlerts)
                    Toggle("اهتزاز خفيف مع كل تسبيحة", isOn: $haptics)
                } footer: { Text("العد يتوقف لحظة كلام التطبيق فقط، عشان ما يعد صوته.") }

                Section {
                    Toggle("نَفَس الصباح عند أول فتح", isOn: $morningBreath)
                } footer: { Text("يظهر مرة في اليوم بين ٤ و١١ صباحاً، ويمكن تخطيه.") }

                Section {
                    Toggle("إشعار يومي بالآية", isOn: $dailyVerse)
                    if dailyVerse { DatePicker("الوقت", selection: dailyTime, displayedComponents: .hourAndMinute) }
                    if notificationsDenied { Button("السماح بالإشعارات من الإعدادات") { openSystemSettings() } }
                } header: { Text("آية كل يوم") } footer: { Text("آية فيها بشرى أو حكمة، تتغير كل يوم.") }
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
                    LabeledContent("التعرّف داخل الجوال", value: model.listener.supportsOnDevice ? "متاح" : "غير متاح")
                    Toggle("بدون إنترنت فقط", isOn: $onDeviceOnly)
                } header: { Text("الخصوصية") } footer: {
                    Text("التطبيق ما يحفظ صوتك ولا يرسله لنا. إذا كان التعرّف داخل الجوال متاحاً يُستخدم دائماً، وإلا يعالج الصوت عند Apple. يمكن تفعيل «بدون إنترنت فقط» لمنع ذلك.")
                }
                Section {
                    LabeledContent("الإصدار", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                }
            }
            .navigationTitle("الإعدادات")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("تم") { dismiss() } } }
        }
    }
}
