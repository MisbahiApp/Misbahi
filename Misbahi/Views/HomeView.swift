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

    private var isWaiting: Bool { model.mode == .waitingForRequest }

    var body: some View {
        NavigationStack {
            List {
                Section { listenPanel }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)

                Section {
                    Button(action: openMorning) {
                        HStack(spacing: 14) {
                            Image(systemName: "wind").font(.title2).foregroundStyle(Theme.accent)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("نَفَس الصباح").font(Theme.naskh(22)).foregroundStyle(Theme.ink)
                                Text("ثلاثة أنفاس مع «يا رب» و«يا الله»، ثم اسم اليوم").font(.footnote).foregroundStyle(Theme.soft)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if let verse = DailyContent.shared.verse(on: today) { VerseCard(verse: verse) }
                    NavigationLink { NamesView() } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("أسماء الله الحسنى").font(Theme.naskh(22)).foregroundStyle(Theme.ink)
                            if let name = DailyContent.shared.name(on: today) {
                                Text("اسم اليوم: \(name.name)، \(name.meaning)").font(.footnote).foregroundStyle(Theme.soft)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
                .listRowBackground(Color.clear)
                .listRowSeparatorTint(Theme.line)

                if !model.store.custom.isEmpty {
                    Section("أذكاري") {
                        ForEach(model.store.custom) { dhikr in
                            row(dhikr)
                                .swipeActions {
                                    Button("حذف", role: .destructive) { model.store.delete(dhikr) }
                                    Button("تعديل") { edit(dhikr) }.tint(Theme.bead)
                                }
                                .contextMenu {
                                    Button("تعديل") { edit(dhikr) }
                                    Button("حذف", role: .destructive) { model.store.delete(dhikr) }
                                }
                        }
                    }
                }
                Section("مقترحات") {
                    ForEach(Dhikr.suggestions) { row($0) }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.backdrop.ignoresSafeArea())
            .navigationTitle("مسباحي")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { edit(Dhikr.single(UUID().uuidString, "")) } label: { Label("ذكر جديد", systemImage: "plus") }
                    Button { model.stopWaiting(); showStats = true } label: { Label("السجل", systemImage: "chart.bar.fill") }
                    Button { model.stopWaiting(); showSettings = true } label: { Label("الإعدادات", systemImage: "gearshape.fill") }
                }
            }
            .sheet(item: $editing, onDismiss: listenAgain) { EditorView(dhikr: $0) }
            .sheet(isPresented: $showStats, onDismiss: listenAgain) { StatsView() }
            .sheet(isPresented: $showSettings, onDismiss: listenAgain) { SettingsView() }
            .fullScreenCover(isPresented: $showMorning, onDismiss: morningClosed) {
                MorningView(name: DailyContent.shared.name(on: today)) { afterMorning = $0 }
            }
            .onAppear {
                openMorningIfDue()
                listenAgain()
            }
        }
        // Outside the stack, so counting can also start from the names screen.
        .fullScreenCover(isPresented: Binding(get: { model.dhikr != nil }, set: { if !$0 { model.close() } }), onDismiss: listenAgain) {
            CounterView()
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
            .accessibilityLabel(isWaiting ? "إيقاف الاستماع" : "بدء الاستماع")

            Text(headline)
                .font(Theme.naskh(25))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text("مثال: «ابيك تعد لي كم مرة أقول أستغفر الله، ونبهني عند ١٠٠»")
                .font(.footnote)
                .foregroundStyle(Theme.soft)
                .multilineTextAlignment(.center)
            if model.listener.status == .noPermission {
                Button("السماح بالمايك من الإعدادات") { openSystemSettings() }.buttonStyle(OutlineButton())
            }
            Text("اليوم \(model.store.total(on: Date()).arabic) تسبيحة")
                .font(.subheadline)
                .foregroundStyle(Theme.soft)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var headline: String {
        if let hint = model.hint { return hint }
        if isWaiting { return model.heard.isEmpty ? "أسمعك، وش أعد لك؟" : model.heard }
        switch model.listener.status {
        case .noPermission: return "أحتاج إذن المايك عشان أعد لك"
        case .unavailable: return "التعرّف على الصوت غير متاح الآن"
        default: return "اضغط وقل وش أعد لك"
        }
    }

    private func row(_ dhikr: Dhikr) -> some View {
        Button { model.open(dhikr) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(dhikr.title).font(Theme.naskh(22)).foregroundStyle(Theme.ink)
                if dhikr.isSequence {
                    Text(dhikr.steps.map { "\(($0.target ?? 0).arabic) \($0.text)" }.joined(separator: "، "))
                        .font(.footnote).foregroundStyle(Theme.soft)
                } else if let target = model.store.target(for: dhikr) {
                    Text("الهدف \(target.arabic)").font(.footnote).foregroundStyle(Theme.soft)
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
