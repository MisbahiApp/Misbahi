import Charts
import SwiftUI

struct StatsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var confirmClear = false

    private struct Day: Identifiable {
        let id: String
        let name: String
        let count: Int
    }

    private var week: [Day] {
        let formatter = DateFormatter()
        formatter.locale = LanguageStore.shared.locale
        formatter.dateFormat = "EEE"
        return (0..<7).reversed().compactMap { back in
            guard let date = Calendar.current.date(byAdding: .day, value: -back, to: Date()) else { return nil }
            return Day(id: Store.dayKey(date), name: back == 0 ? L("اليوم", "Today") : formatter.string(from: date), count: model.store.total(on: date))
        }
    }

    private struct Total: Identifiable {
        let id: String
        let title: String
        let count: Int
    }

    private var totals: [Total] {
        var sums: [String: Int] = [:]
        for day in model.store.history.values { for (id, n) in day { sums[id, default: 0] += n } }
        return sums.filter { $0.value > 0 }
            .map { Total(id: $0.key, title: model.store.titles[$0.key] ?? L("ذكر", "Dhikr"), count: $0.value) }
            .sorted { $0.count > $1.count }
    }

    var body: some View {
        NavigationStack {
            List {
                if totals.isEmpty {
                    ContentUnavailableView(L("ما فيه تسبيحات بعد", "Nothing counted yet"), systemImage: "circle.dotted", description: Text(L("مع أول تسبيحة، يظهر سجلك هنا.", "Your history appears here after your first dhikr.")))
                } else {
                    Section(L("آخر ٧ أيام", "Last 7 days")) {
                        Chart(week) { day in
                            BarMark(x: .value(L("اليوم", "Today"), day.name), y: .value(L("العدد", "Count"), day.count))
                                .foregroundStyle(Theme.bead)
                                .cornerRadius(5)
                                .annotation(position: .top) {
                                    if day.count > 0 { Text(day.count.digits).font(.caption2) }
                                }
                        }
                        .chartYAxis(.hidden)
                        .frame(height: 190)
                        .padding(.vertical, 8)
                    }
                    Section(L("المجموع", "Totals")) {
                        ForEach(totals) { item in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).font(Theme.naskh(19)).lineLimit(2)
                                    if let gloss = Gloss.of(item.title) { Text(gloss.sound).font(.footnote).foregroundStyle(.secondary) }
                                }
                                Spacer()
                                Text(item.count.digits).font(.title3.weight(.semibold))
                            }
                        }
                    }
                    Button(L("مسح السجل", "Clear history"), role: .destructive) { confirmClear = true }
                }
            }
            .navigationTitle(L("السجل", "History"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("تم", "Done")) { dismiss() } } }
            .confirmationDialog(L("مسح كل السجل؟ لا يمكن استرجاعه.", "Clear all history? This can't be undone."), isPresented: $confirmClear, titleVisibility: .visible) {
                Button(L("مسح", "Clear"), role: .destructive) { model.store.clearHistory() }
            }
        }
    }
}
