import SwiftUI
import SwiftData
import Charts

struct AnalyticsView: View {
    @Query private var expenses: [LocalExpense]
    @State private var offset = 0

    private struct Bucket: Identifiable {
        let id: String
        let amount: Decimal
        let color: Color
        var value: Double { NSDecimalNumber(decimal: amount).doubleValue / 100 }
        var label: String {
            if amount <= Decimal(Int64.max), amount >= Decimal(Int64.min) {
                return BYN.format(NSDecimalNumber(decimal: amount).int64Value) + " BYN"
            }
            return (amount / 100).formatted(.number.precision(.fractionLength(2))
                .locale(Locale(identifier: "ru_BY"))) + " BYN"
        }
    }

    private let accent = Color(red: 0.1, green: 0.82, blue: 0.59)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Picker("Месяц", selection: $offset) {
                    Text("Текущий").tag(0)
                    Text("Предыдущий").tag(-1)
                }
                .pickerStyle(.segmented)
                TimelineView(.everyMinute) { context in
                    report(now: context.date)
                }
            }
            .padding()
        }
        .background(Color(red: 0.08, green: 0.09, blue: 0.11))
        .environment(\.colorScheme, .dark)
        .navigationTitle("Аналитика")
    }

    @ViewBuilder
    private func report(now: Date) -> some View {
        let calendar = Calendar.current
        if let anchor = calendar.date(byAdding: .month, value: offset, to: now),
           let month = calendar.dateInterval(of: .month, for: anchor) {
            let rows = expenses.filter { $0.date >= month.start && $0.date < month.end }
            let total = rows.reduce(Decimal.zero) { $0 + Decimal($1.cents) }
            VStack(alignment: .leading, spacing: 12) {
                Text(month.start.formatted(.dateTime.month(.wide).year()
                    .locale(Locale(identifier: "ru_BY"))))
                    .foregroundStyle(.secondary)
                Text(Bucket(id: "", amount: total, color: accent).label)
                    .font(.largeTitle.bold())
                    .foregroundStyle(accent)
                    .accessibilityIdentifier("monthlyExpense")
                if rows.isEmpty {
                    ContentUnavailableView("Нет расходов", systemImage: "chart.pie",
                        description: Text("Добавьте расход или выберите другой месяц."))
                } else {
                    categories(rows)
                    if total >= 400, total <= Decimal(Int64.max) {
                        let cups = NSDecimalNumber(decimal: total).int64Value / 400
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Что можно было купить", systemImage: "cup.and.saucer.fill")
                                .font(.headline)
                            Text("Кофе по 4 BYN · до \(cups) шт.")
                            Text("Для примера взята условная цена. Сравнение не меняет баланс.")
                                .font(.caption)
                        }
                        .foregroundStyle(.yellow)
                        .padding()
                        .background(Color.yellow.opacity(0.10), in: RoundedRectangle(cornerRadius: 16))
                    }
                    daily(rows, calendar: calendar, anchor: anchor)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func categories(_ rows: [LocalExpense]) -> some View {
        let names = ["Продукты", "Транспорт", "Кафе", "Дом", "Здоровье", "Прочее"]
        let colors: [Color] = [accent, .blue, .yellow, .pink, .orange, .purple]
        let groups = Dictionary(grouping: rows) { names.contains($0.category) ? $0.category : "Прочее" }
        let buckets = names.indices.compactMap { i -> Bucket? in
            guard let group = groups[names[i]] else { return nil }
            return Bucket(id: names[i], amount: group.reduce(Decimal.zero) { $0 + Decimal($1.cents) },
                          color: colors[i])
        }
        return VStack(alignment: .leading, spacing: 12) {
            Text("По категориям").font(.headline)
            if buckets.allSatisfy({ $0.amount > 0 }) {
                Chart(buckets) { item in
                    SectorMark(angle: .value("BYN", item.value),
                               innerRadius: .ratio(0.68), angularInset: 1)
                        .foregroundStyle(item.color)
                }
                .frame(height: 190)
                .accessibilityHidden(true)
            }
            ForEach(buckets) { item in
                HStack {
                    Circle().fill(item.color).frame(width: 10, height: 10)
                    Text(item.id)
                    Spacer()
                    Text(item.label).monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func daily(_ rows: [LocalExpense], calendar: Calendar, anchor: Date) -> some View {
        let groups = Dictionary(grouping: rows) { calendar.component(.day, from: $0.date) }
        let days = calendar.range(of: .day, in: .month, for: anchor) ?? (1..<32)
        return VStack(alignment: .leading) {
            Text("По дням, BYN").font(.headline)
            Chart(Array(days), id: \.self) { day in
                let sum = (groups[day] ?? []).reduce(Decimal.zero) { $0 + Decimal($1.cents) }
                let bucket = Bucket(id: String(day), amount: sum, color: accent)
                BarMark(x: .value("День", day), y: .value("BYN", bucket.value))
                    .foregroundStyle(accent)
                    .accessibilityLabel(Text("День \(day)"))
                    .accessibilityValue(Text(bucket.label))
            }
            .frame(height: 200)
        }
    }
}
