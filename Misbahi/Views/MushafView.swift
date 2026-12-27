import SwiftUI

/// Where to open the reader.
struct ReadingPlace: Hashable, Identifiable {
    let verse: Int
    /// True when reading today's wird, so the reader can offer to mark it finished.
    var isWird = false
    var id: Int { verse * 2 + (isWird ? 1 : 0) }
}

/// The home card: today's wird, or an invitation to start one.
struct WirdCard: View {
    @Environment(AppModel.self) private var model
    @State private var quran: Quran?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L("المصحف والورد اليومي", "Quran and daily reading")).font(Theme.heading(22)).foregroundStyle(Theme.ink)
            Text(line).font(.footnote).foregroundStyle(Theme.soft)
        }
        .padding(.vertical, 6)
        .task { quran = await Quran.load() }
    }

    private var line: String {
        guard let quran, let plan = model.wird.plan, let portion = model.wird.portion(in: quran) else {
            return L("المصحف كامل، وحدد وردك: حزب أو جزء أو سورة كل يوم", "The whole Mushaf. Choose a daily hizb, juz or surah.")
        }
        if model.wird.isDoneToday() { return L("تم ورد اليوم، تقبّل الله", "Today's reading is done. May Allah accept.") }
        let text = quran.describe(portion, unit: plan.unit)
        return L("وردك اليوم: \(text.title)", "Today: \(text.title)")
    }
}

/// Today's wird, then the list of surahs or juz.
struct MushafView: View {
    @Environment(AppModel.self) private var model
    @State private var quran: Quran?
    @State private var didFail = false
    @State private var byJuz = false
    @State private var search = ""
    @State private var showPlan = false
    @State private var place: ReadingPlace?

    var body: some View {
        Group {
            if let quran { list(quran) } else if didFail {
                ContentUnavailableView(L("ما قدرنا نفتح المصحف", "The Quran couldn't be opened"), systemImage: "book.closed", description: Text(L("احذف التطبيق ونزّله مرة ثانية.", "Please delete the app and install it again.")))
            } else { ProgressView() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.backdrop.ignoresSafeArea())
        .navigationTitle(L("المصحف", "Quran"))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: L("اسم السورة أو رقمها", "Surah name or number"))
        .navigationDestination(item: $place) { place in
            if let quran { ReaderView(quran: quran, place: place) }
        }
        .sheet(isPresented: $showPlan) {
            if let quran { WirdPlanView(quran: quran).appStyle() }
        }
        .task {
            quran = await Quran.load()
            didFail = quran == nil
            #if DEBUG
            if let quran, let page = Int(UserDefaults.standard.string(forKey: "openQuran") ?? ""), place == nil { place = ReadingPlace(verse: quran.verses(onPage: page).lowerBound) }
            #endif
        }
        .onAppear { model.holdListening(true) }
        .onDisappear {
            model.holdListening(false)
            model.listenIfWanted()
        }
    }

    private func list(_ quran: Quran) -> some View {
        List {
            if search.isEmpty {
                Section { wird(quran) }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                Section {
                    row(title: L("متابعة القراءة", "Continue reading"),
                        detail: L("صفحة \(model.wird.lastPage.digits)، \(quran.surah(at: quran.verses(onPage: model.wird.lastPage).lowerBound).title)",
                                  "Page \(model.wird.lastPage.digits), \(quran.surah(at: quran.verses(onPage: model.wird.lastPage).lowerBound).title)"),
                        verse: quran.verses(onPage: model.wird.lastPage).lowerBound)
                    Picker(L("العرض", "Show"), selection: $byJuz) {
                        Text(L("السور", "Surahs")).tag(false)
                        Text(L("الأجزاء", "Juz")).tag(true)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
            }
            if byJuz, search.isEmpty {
                ForEach(1...30, id: \.self) { juz in
                    let first = quran.index.firstIndex(.juz, juz) ?? 0
                    row(title: L("الجزء \(juz.digits)", "Juz \(juz.digits)"),
                        detail: L("يبدأ من \(quran.place(first))، صفحة \(quran.page(at: first).digits)", "Starts at \(quran.place(first)), page \(quran.page(at: first).digits)"), verse: first)
                }
            } else {
                let found = matches(quran)
                ForEach(found) { surah in
                    let first = quran.starts[surah.id - 1]
                    row(title: "\(surah.id.digits). \(surah.shortTitle)",
                        detail: L("\(surah.isMeccan ? "مكية" : "مدنية")، آياتها \(surah.count.digits)، صفحة \(quran.page(at: first).digits)",
                                  "\(surah.meaningEn), \(surah.count) verses, page \(quran.page(at: first))"), verse: first)
                }
                if found.isEmpty { Text(L("ما لقيت سورة بهذا الاسم", "No surah matches")).foregroundStyle(Theme.soft).listRowBackground(Color.clear) }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private func matches(_ quran: Quran) -> [Surah] {
        let query = ArabicText.normalize(search)
        guard !query.isEmpty else { return quran.surahs }
        return quran.surahs.filter { String($0.id) == query || ArabicText.normalize([$0.name, $0.nameEn, $0.meaningEn].joined(separator: " ")).contains(query) }
    }

    private func row(title: String, detail: String, verse: Int) -> some View {
        Button { place = ReadingPlace(verse: verse) } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Theme.heading(21)).foregroundStyle(Theme.ink)
                Text(detail).font(.footnote).foregroundStyle(Theme.soft)
            }
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
        .listRowSeparatorTint(Theme.line)
    }

    private func wird(_ quran: Quran) -> some View {
        VStack(spacing: 12) {
            if let plan = model.wird.plan, let portion = model.wird.portion(in: quran) {
                let text = quran.describe(portion, unit: plan.unit)
                let done = model.wird.isDoneToday()
                Text(done ? L("تم ورد اليوم، تقبّل الله", "Today's reading is done. May Allah accept.") : L("وردك اليوم", "Today's reading"))
                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.accent)
                Text(done ? L("التالي: \(text.title)", "Next: \(text.title)") : text.title).font(Theme.heading(28)).foregroundStyle(Theme.ink)
                Text(text.places).font(.subheadline).foregroundStyle(Theme.soft)
                ProgressView(value: Double(model.wird.progress.position), total: Double(quran.verses.count)).tint(Theme.accent)
                Text(progressLine(quran, plan)).font(.footnote).foregroundStyle(Theme.soft)
                Button(done ? L("اقرأ زيادة", "Read more") : L("ابدأ الورد", "Start reading")) { place = ReadingPlace(verse: portion.lowerBound, isWird: true) }
                    .buttonStyle(FilledButton())
                Button(L("تغيير الورد", "Change the plan")) { showPlan = true }.buttonStyle(OutlineButton())
            } else {
                Text(L("ورد يومي على اتفاقك", "A daily reading that suits you")).font(Theme.heading(26)).foregroundStyle(Theme.ink)
                Text(L("حزب أو جزء أو سورة أو عدد صفحات كل يوم، مع تذكير بالوقت اللي يناسبك.", "A hizb, a juz, a surah or some pages each day, with a reminder at a time you choose."))
                    .font(.subheadline).foregroundStyle(Theme.soft)
                Button(L("تحديد الورد", "Choose a plan")) { showPlan = true }.buttonStyle(FilledButton())
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(18)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20))
    }

    private func progressLine(_ quran: Quran, _ plan: WirdPlan) -> String {
        let days = WirdEngine.daysToFinish(plan, from: model.wird.progress.position, in: quran.index)
        let done = model.wird.progress.daysDone
        let khatmas = model.wird.progress.completions
        var parts = [L("باقي على الختمة: \(days.digits) يوم", "Days left to finish: \(days)"), L("أيام الورد: \(done.digits)", "Days read: \(done)")]
        if khatmas > 0 { parts.append(L("الختمات: \(khatmas.digits)", "Completed: \(khatmas)")) }
        return parts.joined(separator: " · ")
    }
}

/// Reading page by page, following the pages of the Madinah Mushaf.
struct ReaderView: View {
    let quran: Quran
    let place: ReadingPlace

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage("quranSize") private var size = 24.0
    @State private var page: Int?
    @State private var finished = false

    init(quran: Quran, place: ReadingPlace) {
        self.quran = quran
        self.place = place
        _page = State(initialValue: quran.page(at: place.verse))
    }

    private var current: Int { page ?? 1 }

    var body: some View {
        VStack(spacing: 0) {
            // A Mushaf always turns from right to left, in both languages.
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(1...Quran.pageCount, id: \.self) { number in
                        MushafPage(quran: quran, page: number, size: size, wird: wirdRange)
                            .containerRelativeFrame(.horizontal)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $page)
            .scrollIndicators(.hidden)
            .environment(\.layoutDirection, .rightToLeft)
            footer
        }
        .background(Theme.surface.ignoresSafeArea())
        .navigationTitle(quran.surah(at: quran.verses(onPage: current).lowerBound).title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { size = max(18, size - 2) } label: { Label(L("خط أصغر", "Smaller text"), systemImage: "textformat.size.smaller") }.disabled(size <= 18)
                Button { size = min(44, size + 2) } label: { Label(L("خط أكبر", "Larger text"), systemImage: "textformat.size.larger") }.disabled(size >= 44)
            }
        }
        .onAppear {
            model.holdListening(true)
            UIApplication.shared.isIdleTimerDisabled = true
            model.wird.opened(page: current)
        }
        .onDisappear {
            model.holdListening(false)
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onChange(of: page) { _, new in if let new { model.wird.opened(page: new) } }
        .alert(L("تقبّل الله", "May Allah accept"), isPresented: $finished) {
            Button(L("تم", "Done")) { dismiss() }
        } message: { Text(finishedMessage) }
    }

    private var wirdRange: ClosedRange<Int>? { place.isWird && !finished ? model.wird.portion(in: quran) : nil }

    private var finishedMessage: String {
        guard let plan = model.wird.plan, let next = model.wird.portion(in: quran) else { return "" }
        if next.lowerBound == 0 { return L("أتممت ختمة كاملة، مبارك عليك. الورد التالي من البداية.", "You have completed the whole Quran. Your next reading starts from the beginning.") }
        return L("أتممت وردك. التالي: \(quran.describe(next, unit: plan.unit).title)", "You finished your reading. Next: \(quran.describe(next, unit: plan.unit).title)")
    }

    private var footer: some View {
        let first = quran.verses(onPage: current).lowerBound
        return VStack(spacing: 8) {
            if let wird = wirdRange {
                let last = quran.page(at: wird.upperBound)
                if current >= last {
                    Button(L("أتممت الورد", "I finished my reading")) {
                        model.wird.finishPortion(in: quran)
                        finished = true
                    }
                    .buttonStyle(FilledButton())
                } else {
                    Text(L("وردك إلى صفحة \(last.digits)، عند \(quran.place(wird.upperBound))", "Read to page \(last), \(quran.place(wird.upperBound))"))
                        .font(.footnote.weight(.medium)).foregroundStyle(Theme.accent)
                }
            }
            Text(L("صفحة \(current.digits) · الجزء \(quran.juz(at: first).digits) · الحزب \(quran.index.group(.hizb, of: first).digits)",
                   "Page \(current) · Juz \(quran.juz(at: first)) · Hizb \(quran.index.group(.hizb, of: first))"))
                .font(.footnote).foregroundStyle(Theme.soft)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
    }
}

private struct MushafPage: View {
    let quran: Quran
    let page: Int
    let size: Double
    let wird: ClosedRange<Int>?

    private struct Block: Identifiable {
        let id: Int
        let surah: Surah
        let startsSurah: Bool
        let verses: Range<Int>
    }

    /// A page can hold the end of one surah and the start of others.
    private var blocks: [Block] {
        var result: [Block] = []
        let all = quran.verses(onPage: page)
        var start = all.lowerBound
        while start < all.upperBound {
            let surah = quran.surah(at: start)
            let end = min(quran.starts[surah.id - 1] + surah.count, all.upperBound)
            result.append(Block(id: start, surah: surah, startsSurah: quran.number(at: start) == 1, verses: start..<end))
            start = end
        }
        return result
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ForEach(blocks) { block in
                    if block.startsSurah {
                        Text("سورة \(block.surah.name)")
                            .font(Theme.naskh(size + 4))
                            .foregroundStyle(Theme.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.tassel, lineWidth: 1.5))
                        // Al-Fatiha counts the basmala as its first verse, and at-Tawbah has none.
                        if block.surah.id != 1, block.surah.id != 9 {
                            Text(Quran.basmala).font(Theme.quran(size)).foregroundStyle(Theme.ink)
                        }
                    }
                    text(block)
                        .lineSpacing(size * 0.35)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
    }

    private func text(_ block: Block) -> Text {
        var result = AttributedString()
        for verse in block.verses {
            // The end-of-verse sign draws itself around the digits that follow it.
            var part = AttributedString("\(quran.verses[verse]) \u{06DD}\(quran.number(at: verse).arabic) ")
            let isOutside = wird.map { !$0.contains(verse) } ?? false
            part.foregroundColor = isOutside ? Theme.soft.opacity(0.55) : Theme.ink
            result.append(part)
        }
        return Text(result).font(Theme.quran(size))
    }
}

/// The agreement: how much each day, from where, and when to be reminded.
struct WirdPlanView: View {
    let quran: Quran

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var plan = WirdPlan()
    @State private var keepsPlace = false
    @State private var startUnit = WirdPlan.Unit.surah
    @State private var startNumber = 1
    @State private var notificationsDenied = false

    init(quran: Quran) { self.quran = quran }

    private var start: Int { keepsPlace ? model.wird.progress.position : (quran.index.firstIndex(startUnit, startNumber) ?? 0) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(L("كل يوم", "Each day"), selection: $plan.unit) {
                        ForEach([WirdPlan.Unit.hizb, .juz, .surah, .page, .quarter], id: \.self) { Text($0.name).tag($0) }
                    }
                    Stepper(value: $plan.amount, in: 1...WirdPlan.limit(plan.unit)) {
                        LabeledContent(plan.unit.pluralName, value: plan.amount.digits)
                    }
                } header: { Text(L("الورد", "Daily amount")) } footer: { Text(summary) }

                Section(L("أو ختمة خلال", "Or finish in")) {
                    ForEach([30, 60, 90], id: \.self) { days in
                        Button(L("\(days.digits) يوم: \(WirdPlan.pagesPerDay(finishingIn: days).digits) صفحات تقريباً كل يوم", "\(days) days: about \(WirdPlan.pagesPerDay(finishingIn: days)) pages a day")) {
                            plan.unit = .page
                            plan.amount = WirdPlan.pagesPerDay(finishingIn: days)
                        }
                    }
                }

                Section(L("البداية", "Starting point")) {
                    if model.wird.progress.position > 0 {
                        Toggle(L("أكمّل من \(quran.place(model.wird.progress.position))", "Continue from \(quran.place(model.wird.progress.position))"), isOn: $keepsPlace)
                    }
                    if !keepsPlace {
                        Picker(L("البداية من", "Start from"), selection: $startUnit) {
                            ForEach([WirdPlan.Unit.surah, .juz, .page], id: \.self) { Text($0.name).tag($0) }
                        }
                        Picker(startUnit.name, selection: $startNumber) {
                            ForEach(1...last(startUnit), id: \.self) { n in
                                Text(startUnit == .surah ? "\(n.digits). \(quran.surahs[n - 1].shortTitle)" : n.digits).tag(n)
                            }
                        }
                        .pickerStyle(.navigationLink)
                    }
                }

                Section {
                    Toggle(L("تذكير يومي", "Daily reminder"), isOn: $plan.remindsDaily)
                    if plan.remindsDaily { DatePicker(L("الوقت", "Time"), selection: time, displayedComponents: .hourAndMinute) }
                    if notificationsDenied { Button(L("السماح بالإشعارات من الإعدادات", "Allow notifications in Settings")) { openSystemSettings() } }
                } footer: { Text(L("إذا فاتك يوم، يبقى وردك نفسه ينتظرك. وإذا أتممته، ما نذكّرك في نفس اليوم.", "If you miss a day, the same reading waits for you. Once it's done, you won't be reminded again that day.")) }

                if model.wird.plan != nil {
                    Button(L("إيقاف الورد", "Stop the daily reading"), role: .destructive) {
                        model.wird.removePlan()
                        dismiss()
                    }
                }
            }
            .navigationTitle(L("الورد اليومي", "Daily reading"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("إلغاء", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(L("حفظ", "Save"), action: save) }
            }
            .onChange(of: plan.unit) { _, unit in plan.amount = min(plan.amount, WirdPlan.limit(unit)) }
            .onChange(of: startUnit) { startNumber = 1 }
            .onChange(of: plan.remindsDaily) { _, isOn in
                guard isOn else { return }
                Task {
                    let allowed = await DailyReminder.requestPermission()
                    notificationsDenied = !allowed
                    if !allowed { plan.remindsDaily = false }
                }
            }
            .onAppear {
                if let saved = model.wird.plan { plan = saved }
                keepsPlace = model.wird.progress.position > 0
            }
        }
    }

    private func last(_ unit: WirdPlan.Unit) -> Int { quran.index.group(unit, of: quran.verses.count - 1) }

    private var summary: String {
        let portion = WirdEngine.portion(plan, from: start, in: quran.index)
        let days = WirdEngine.daysToFinish(plan, from: start, in: quran.index)
        return L("أول ورد: \(quran.describe(portion, unit: plan.unit).places). وتوصل آخر المصحف خلال \(days.digits) يوم تقريباً.",
                 "First reading: \(quran.describe(portion, unit: plan.unit).places). You reach the end of the Quran in about \(days) days.")
    }

    private var time: Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: plan.minutes / 60, minute: plan.minutes % 60, second: 0, of: Date()) ?? Date() },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                plan.minutes = (parts.hour ?? 20) * 60 + (parts.minute ?? 0)
            }
        )
    }

    private func save() {
        model.wird.setPlan(plan, startingAt: keepsPlace ? nil : start)
        dismiss()
    }
}
