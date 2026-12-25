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
        formatter.locale = Locale(identifier: "ar")
        formatter.dateFormat = "EEE"
        return (0..<7).reversed().compactMap { back in
            guard let date = Calendar.current.date(byAdding: .day, value: -back, to: Date()) else { return nil }
            return Day(id: Store.dayKey(date), name: back == 0 ? "اليوم" : formatter.string(from: date), count: model.store.total(on: date))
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
            .map { Total(id: $0.key, title: model.store.titles[$0.key] ?? "ذكر", count: $0.value) }
            .sorted { $0.count > $1.count }
    }

    var body: some View {
        NavigationStack {
            List {
                if totals.isEmpty {
                    ContentUnavailableView("ما فيه تسبيحات بعد", systemImage: "circle.dotted", description: Text("مع أول تسبيحة، يظهر سجلك هنا."))
                } else {
                    Section("آخر ٧ أيام") {
                        Chart(week) { day in
                            BarMark(x: .value("اليوم", day.name), y: .value("العدد", day.count))
                                .foregroundStyle(Theme.bead)
                                .cornerRadius(5)
                                .annotation(position: .top) {
                                    if day.count > 0 { Text(day.count.arabic).font(.caption2) }
                                }
                        }
                        .chartYAxis(.hidden)
                        .frame(height: 190)
                        .padding(.vertical, 8)
                    }
                    Section("المجموع") {
                        ForEach(totals) { item in
                            HStack {
                                Text(item.title).font(Theme.naskh(19)).lineLimit(2)
                                Spacer()
                                Text(item.count.arabic).font(.title3.weight(.semibold))
                            }
                        }
                    }
                    Button("مسح السجل", role: .destructive) { confirmClear = true }
                }
            }
            .navigationTitle("السجل")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("تم") { dismiss() } } }
            .confirmationDialog("مسح كل السجل؟ لا يمكن استرجاعه.", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("مسح", role: .destructive) { model.store.clearHistory() }
            }
        }
    }
}
