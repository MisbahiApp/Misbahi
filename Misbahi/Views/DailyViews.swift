import SwiftUI

struct VerseCard: View {
    let verse: Verse

    var body: some View {
        VStack(spacing: 10) {
            Text(verse.heading).font(.footnote.weight(.semibold)).foregroundStyle(Theme.accent)
            Text(verse.quoted)
                .font(Theme.quran(22))
                .foregroundStyle(Theme.ink)
                .lineSpacing(8)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if LanguageStore.shared.isEnglish {
                Text(verse.textEn)
                    .font(.body)
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Meaning of the verse, in our own words").font(.caption).foregroundStyle(Theme.soft)
            }
            HStack(spacing: 14) {
                Text(verse.source).font(.footnote).foregroundStyle(Theme.soft)
                ShareLink(item: verse.shareText) {
                    Label(L("مشاركة", "Share"), systemImage: "square.and.arrow.up").labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.borderless)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(18)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20))
    }
}

struct NamesView: View {
    @Environment(AppModel.self) private var model
    @State private var search = ""
    @State private var selected: DivineName?
    @State private var toCount: DivineName?

    private var names: [DivineName] {
        let query = ArabicText.normalize(search)
        guard !query.isEmpty else { return DailyContent.shared.names }
        return DailyContent.shared.names.filter { ArabicText.normalize([$0.name, $0.meaning, $0.nameEn, $0.meaningEn].joined(separator: " ")).contains(query) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if search.isEmpty { virtue }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 10)], spacing: 10) {
                    ForEach(names) { name in
                        Button { selected = name } label: {
                            VStack(spacing: 2) {
                                Text(name.name)
                                    .font(Theme.naskh(23))
                                    .foregroundStyle(Theme.ink)
                                    .multilineTextAlignment(.center)
                                    .minimumScaleFactor(0.6)
                                if LanguageStore.shared.isEnglish {
                                    Text(name.nameEn).font(.caption).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
                                }
                                Text(name.id.digits).font(.caption2).foregroundStyle(Theme.soft)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity, minHeight: 84)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                        }
                        .buttonStyle(.plain)
                    }
                }
                if names.isEmpty { Text(L("ما لقيت اسم بهذا البحث", "No name matches your search")).foregroundStyle(Theme.soft) }
                Text(L("ترتيب الأسماء من رواية الترمذي المشهورة. المعاني والتأملات كتابة مختصرة، وليست أحاديث.", "The order follows the well-known narration in al-Tirmidhi. The meanings and reflections are our own short notes, not hadith."))
                    .font(.caption).foregroundStyle(Theme.soft)
            }
            .padding(16)
        }
        .background(Theme.backdrop.ignoresSafeArea())
        .navigationTitle(L("أسماء الله الحسنى", "The 99 Names of Allah"))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: L("البحث عن اسم أو معنى", "Search for a name or meaning"))
        .onAppear { model.holdListening(true) }
        .onDisappear {
            model.holdListening(false)
            model.listenIfWanted()
        }
        .sheet(item: $selected, onDismiss: startCounting) { name in
            NameDetail(name: name) {
                toCount = name
                selected = nil
            }
            .appStyle()
            .presentationDetents([.medium, .large])
        }
    }

    private var virtue: some View {
        VStack(spacing: 10) {
            Text("\u{200F}﴿\(DailyContent.virtueVerse)﴾\u{200F}").font(Theme.quran(21)).foregroundStyle(Theme.accent)
            if LanguageStore.shared.isEnglish {
                Text("The Most Beautiful Names belong to Allah, so call on Him by them.").foregroundStyle(Theme.ink)
            }
            Text(L("الأعراف، من الآية \(180.digits)", "From Al-A'raf, verse \(180.digits)")).font(.caption).foregroundStyle(Theme.soft)
            Text(L("قال رسول الله ﷺ: «\(DailyContent.virtueHadith)»", "The Messenger of Allah ﷺ said that Allah has ninety-nine names, and whoever encompasses them will enter Paradise.")).font(Theme.heading(20)).foregroundStyle(Theme.ink)
            Text(L("رواه البخاري ومسلم", "Narrated by al-Bukhari and Muslim")).font(.caption).foregroundStyle(Theme.soft)
            Text(L("وإحصاؤها: معرفتها وفهم معانيها، والدعاء بها، والعمل بما تقتضيه.", "To encompass them is to know them, understand them, call on Allah by them and live by them.")).font(.footnote).foregroundStyle(Theme.soft)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    /// Runs after the sheet is gone, so the counter can open over the screen.
    private func startCounting() {
        guard let name = toCount else { return }
        toCount = nil
        model.open(name.dhikr)
    }
}

private struct NameDetail: View {
    let name: DivineName
    let count: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                NameSummary(name: name)
                Button(L("التسبيح بـ «\(name.call)»", "Repeat “\(name.callEn)”"), action: count).buttonStyle(FilledButton())
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(24)
        }
        .background(Theme.backdrop.ignoresSafeArea())
    }
}
