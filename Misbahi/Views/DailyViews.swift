import SwiftUI

struct VerseCard: View {
    let verse: Verse

    var body: some View {
        VStack(spacing: 10) {
            Text("\(verse.kind) اليوم").font(.footnote.weight(.semibold)).foregroundStyle(Theme.accent)
            Text(verse.quoted)
                .font(Theme.naskh(24))
                .foregroundStyle(Theme.ink)
                .lineSpacing(8)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 14) {
                Text(verse.source).font(.footnote).foregroundStyle(Theme.soft)
                ShareLink(item: "\(verse.quoted)\n\(verse.source)") {
                    Label("مشاركة", systemImage: "square.and.arrow.up").labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44)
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
        return DailyContent.shared.names.filter { ArabicText.normalize($0.name + " " + $0.meaning).contains(query) }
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
                                Text(name.id.arabic).font(.caption2).foregroundStyle(Theme.soft)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity, minHeight: 84)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                        }
                        .buttonStyle(.plain)
                    }
                }
                if names.isEmpty { Text("ما لقيت اسم بهذا البحث").foregroundStyle(Theme.soft) }
                Text("ترتيب الأسماء من رواية الترمذي المشهورة، والمعاني مختصرة.")
                    .font(.caption).foregroundStyle(Theme.soft)
            }
            .padding(16)
        }
        .background(Theme.backdrop.ignoresSafeArea())
        .navigationTitle("أسماء الله الحسنى")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "البحث عن اسم أو معنى")
        .onAppear { model.stopWaiting() }
        .sheet(item: $selected, onDismiss: startCounting) { name in
            NameDetail(name: name) {
                toCount = name
                selected = nil
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var virtue: some View {
        VStack(spacing: 10) {
            Text("﴿\(DailyContent.virtueVerse)﴾").font(Theme.naskh(23)).foregroundStyle(Theme.accent)
            Text("الأعراف، من الآية \(180.arabic)").font(.caption).foregroundStyle(Theme.soft)
            Text("قال رسول الله ﷺ: «\(DailyContent.virtueHadith)»").font(Theme.naskh(20)).foregroundStyle(Theme.ink)
            Text("رواه البخاري ومسلم").font(.caption).foregroundStyle(Theme.soft)
            Text("وإحصاؤها: معرفتها وفهم معانيها، والدعاء بها، والعمل بما تقتضيه.").font(.footnote).foregroundStyle(Theme.soft)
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
                Text(name.name).font(Theme.naskh(46, relativeTo: .largeTitle)).foregroundStyle(Theme.accent)
                block("المعنى", name.meaning)
                block("أثره في حياتنا", name.reflection)
                Button("التسبيح بـ «\(name.call)»", action: count).buttonStyle(FilledButton())
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(24)
        }
        .background(Theme.backdrop.ignoresSafeArea())
    }

    private func block(_ title: String, _ text: String) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft)
            Text(text).font(.title3).foregroundStyle(Theme.ink)
        }
    }
}
