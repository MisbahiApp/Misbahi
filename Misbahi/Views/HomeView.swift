import SwiftUI
import UIKit

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: Dhikr?
    @State private var showStats = false
    @State private var showSettings = false
    @State private var today = Date()
    @Environment(\.scenePhase) private var scenePhase
    @State private var showMorning = false
    @State private var afterMorning: Dhikr?
    @State private var path = NavigationPath()

    private var isWaiting: Bool { model.mode == .waitingForRequest }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section { listenPanel }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)

                Section {
                    Button(action: openMorning) {
                        HStack(spacing: 14) {
                            Image(systemName: "wind").font(.title2).foregroundStyle(Theme.accent)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(L("نَفَس الصباح", "Morning breath")).font(Theme.heading(22)).foregroundStyle(Theme.ink)
                                Text(L("ثلاثة أنفاس مع «يا رب» و«يا الله»، ثم اسم اليوم", "Three breaths with “Ya Rabb” and “Ya Allah”, then a name for today")).font(.footnote).foregroundStyle(Theme.soft)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    NavigationLink(value: "quran") { WirdCard() }
                    if let verse = DailyContent.shared.verse(on: today) { VerseCard(verse: verse) }
                    NavigationLink { NamesView() } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L("أسماء الله الحسنى", "The 99 Names of Allah")).font(Theme.heading(22)).foregroundStyle(Theme.ink)
                            if let name = DailyContent.shared.name(on: today) {
                                Text(L("اسم اليوم: \(name.name)، \(name.meaning)", "Today: \(name.nameEn), \(name.meaningEn)")).font(.footnote).foregroundStyle(Theme.soft)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
                .listRowBackground(Color.clear)
                .listRowSeparatorTint(Theme.line)

                if !model.store.custom.isEmpty {
                    Section(L("أذكاري", "My dhikr")) {
                        ForEach(model.store.custom) { dhikr in
                            row(dhikr)
                                .swipeActions {
                                    Button(L("حذف", "Delete"), role: .destructive) { model.store.delete(dhikr) }
                                    Button(L("تعديل", "Edit")) { edit(dhikr) }.tint(Theme.bead)
                                }
                                .contextMenu {
                                    Button(L("تعديل", "Edit")) { edit(dhikr) }
                                    Button(L("حذف", "Delete"), role: .destructive) { model.store.delete(dhikr) }
                                }
                        }
                    }
                }
                Section(L("مقترحات", "Suggestions")) {
                    ForEach(Dhikr.suggestions) { row($0) }
                }
            }
            .id(LanguageStore.shared.layoutID)
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.backdrop.ignoresSafeArea())
            .navigationTitle(L("مسباحي", "Misbahi"))
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { edit(Dhikr.single(UUID().uuidString, "")) } label: { Label(L("ذكر جديد", "New dhikr"), systemImage: "plus") }
                    Button { model.stopWaiting(); showStats = true } label: { Label(L("السجل", "History"), systemImage: "chart.bar.fill") }
                    Button { model.stopWaiting(); showSettings = true } label: { Label(L("الإعدادات", "Settings"), systemImage: "gearshape.fill") }
                }
            }
            .sheet(item: $editing, onDismiss: listenAgain) { EditorView(dhikr: $0).appStyle() }
            .sheet(isPresented: $showStats, onDismiss: listenAgain) { StatsView().appStyle() }
            .sheet(isPresented: $showSettings, onDismiss: listenAgain) { SettingsView().appStyle() }
            .fullScreenCover(isPresented: $showMorning, onDismiss: morningClosed) {
                MorningView(name: DailyContent.shared.name(on: today)) { afterMorning = $0 }.appStyle()
            }
            .navigationDestination(for: String.self) { _ in MushafView() }
            .onAppear {
                #if DEBUG
                if path.isEmpty, UserDefaults.standard.string(forKey: "openQuran") != nil { path.append("quran") } // for screenshots
                #endif
                openMorningIfDue()
                listenAgain()
            }
        }
        // Outside the stack, so counting can also start from the names screen.
        .fullScreenCover(isPresented: Binding(get: { model.dhikr != nil }, set: { if !$0 { model.close() } }), onDismiss: listenAgain) {
            CounterView().appStyle()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            today = Date()
            openMorningIfDue()
        }
    }

    private var listenPanel: some View {
        VStack(spacing: 14) {
            OpeningWords()
            Button {
                if isWaiting { model.stopWaiting() } else { model.waitForRequest() }
            } label: {
                ZStack {
                    BeadRing(lit: isWaiting ? 33 : 0, beads: 33)
                    Circle().fill(isWaiting ? Theme.accent : Theme.bead).padding(52)
                    Image(systemName: "mic.fill")
                        .font(.system(size: 52))
                        .foregroundStyle(isWaiting ? Theme.accentInk : Theme.onBead)
                        .symbolEffect(.pulse, isActive: isWaiting)
                }
                .frame(width: 230, height: 230)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isWaiting ? L("إيقاف الاستماع", "Stop listening") : L("بدء الاستماع", "Start listening"))

            Text(headline)
                .font(Theme.heading(25))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text(L("قل الذكر وأبدأ أعد على طول، أو اطلب بطريقتك: «أبي أستغفر ١٠٠ مرة»", "Just start, for example “Subhan Allah”, and counting begins. Requests in Arabic work too."))
                .font(.footnote)
                .foregroundStyle(Theme.soft)
                .multilineTextAlignment(.center)
            if model.listener.status == .noPermission {
                Button(L("السماح بالمايك من الإعدادات", "Allow the microphone in Settings")) { openSystemSettings() }.buttonStyle(OutlineButton())
            }
            Text(L("اليوم \(model.store.total(on: Date()).digits) تسبيحة", "\(model.store.total(on: Date()).digits) counted today"))
                .font(.subheadline)
                .foregroundStyle(Theme.soft)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var headline: String {
        if let hint = model.hint { return hint }
        if isWaiting { return model.heard.isEmpty ? L("أسمعك، وش أعد لك؟", "I'm listening. What shall I count?") : model.heard }
        switch model.listener.status {
        case .noPermission: return L("أحتاج إذن المايك عشان أعد لك", "I need the microphone to count for you")
        case .unavailable: return L("التعرّف على الصوت غير متاح الآن", "Voice recognition isn't available right now")
        default: return L("اضغط وقل وش أعد لك", "Tap, then say your dhikr")
        }
    }

    private func row(_ dhikr: Dhikr) -> some View {
        Button { model.open(dhikr) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(dhikr.displayTitle).font(dhikr.isSequence ? Theme.heading(22) : Theme.naskh(22)).foregroundStyle(Theme.ink)
                GlossText(text: dhikr.title)
                if dhikr.isSequence {
                    Text(dhikr.steps.map { "\(($0.target ?? 0).digits) \(Gloss.of($0.text)?.sound ?? $0.text)" }.joined(separator: L("، ", ", ")))
                        .font(.footnote).foregroundStyle(Theme.soft)
                } else if let target = model.store.target(for: dhikr) {
                    Text(L("الهدف \(target.digits)", "Goal \(target.digits)")).font(.footnote).foregroundStyle(Theme.soft)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
        .listRowSeparatorTint(Theme.line)
    }

    private func edit(_ dhikr: Dhikr) {
        model.stopWaiting()
        editing = dhikr
    }

    private func listenAgain() {
        model.listenIfWanted()
    }

    private func openMorning() {
        model.holdListening(true)
        showMorning = true
    }

    private func openMorningIfDue() {
        guard MorningView.isDue(), model.dhikr == nil, editing == nil, !showStats, !showSettings, !showMorning else { return }
        openMorning()
    }

    /// Runs after the morning screen is gone, so the counter can open.
    private func morningClosed() {
        model.holdListening(false)
        if let dhikr = afterMorning {
            afterMorning = nil
            model.open(dhikr)
        } else {
            listenAgain()
        }
    }
}

@MainActor func openSystemSettings() {
    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
}
