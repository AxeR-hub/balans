import SwiftUI
import SwiftData

struct Overview: View {
    @Query private var accounts: [LocalAccount]
    @Query(sort: \LocalExpense.date, order: .reverse) private var expenses: [LocalExpense]
    @Query(sort: \LocalGoal.name) private var goals: [LocalGoal]
    @State private var adding = false
    @Environment(\.calendar) private var calendar

    private let emerald = Color(red: 0.30, green: 0.95, blue: 0.74)
    private let gold = Color(red: 1, green: 0.83, blue: 0.40)

    private func sum(_ values: [Int64]) -> Int64? {
        var result: Int64 = 0
        for value in values {
            let (total, overflow) = result.addingReportingOverflow(value)
            guard !overflow else { return nil }
            result = total
        }
        return result
    }

    private var balance: String {
        guard let opening = sum(accounts.map(\.opening)),
              let value = try? BYN.remaining(opening: opening, expenses: expenses.map(\.cents))
        else { return "Ошибка суммы" }
        return BYN.format(value) + " BYN"
    }

    private func monthlyExpenses(_ now: Date) -> String {
        let month = expenses.filter { calendar.isDate($0.date, equalTo: now, toGranularity: .month) }
        guard let total = sum(month.map(\.cents)) else { return "Ошибка суммы" }
        return BYN.format(total) + " BYN"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Общий баланс")
                        Spacer()
                        Image(systemName: "wallet.pass").foregroundStyle(emerald)
                    }
                    Text(balance)
                        .font(.largeTitle.bold()).monospacedDigit()
                        .minimumScaleFactor(0.65)
                        .accessibilityIdentifier("balance")
                }
                .padding(22)
                .background(LinearGradient(colors: [Color(red: 0.05, green: 0.26, blue: 0.21),
                                                    Color(red: 0.03, green: 0.12, blue: 0.11)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 26))

                TimelineView(.periodic(from: .now, by: 60)) { context in
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Расходы за месяц", systemImage: "arrow.down")
                        Text(monthlyExpenses(context.date))
                            .font(.title2.bold()).foregroundStyle(Color(red: 1, green: 0.52, blue: 0.56))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding().background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
                }

                Button { adding = true } label: {
                    Label("Добавить расход", systemImage: "plus")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.borderedProminent).tint(emerald).foregroundStyle(.black)
                .accessibilityIdentifier("addExpense")

                VStack(alignment: .leading, spacing: 8) {
                    Label("До зарплаты", systemImage: "calendar").font(.headline)
                    DailyAllowance()
                }
                .foregroundStyle(gold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding().background(gold.opacity(0.11), in: RoundedRectangle(cornerRadius: 18))

                NavigationLink {
                    GoalsView()
                } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Цели", systemImage: "target")
                            Spacer()
                            Image(systemName: "chevron.right")
                        }
                        if let goal = goals.first {
                            Text(goal.name).font(.headline)
                            if goal.target > 0 {
                                ProgressView(value: min(1, max(0, Double(goal.saved) / Double(goal.target))))
                                    .tint(gold)
                            }
                            Text("\(BYN.format(goal.saved)) из \(BYN.format(goal.target))")
                        }
                    }
                    .foregroundStyle(gold).padding()
                    .background(gold.opacity(0.11), in: RoundedRectangle(cornerRadius: 18))
                }
                .buttonStyle(.plain)

                Text("Последние расходы").font(.title3.bold())
                VStack(alignment: .leading, spacing: 12) {
                    if expenses.isEmpty {
                        Text("Расходов пока нет").foregroundStyle(.secondary)
                    }
                    ForEach(expenses.prefix(5)) { expense in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(expense.note.isEmpty ? expense.category : expense.note).font(.headline)
                            if !expense.note.isEmpty { Text(expense.category) }
                            Text(expense.date, style: .date).font(.caption).foregroundStyle(.secondary)
                            Text("−" + BYN.format(expense.cents) + " BYN").monospacedDigit()
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding().background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
            }
            .padding()
        }
        .background(Color(red: 0.035, green: 0.047, blue: 0.059).ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .navigationTitle("Обзор")
        .sheet(isPresented: $adding) { ExpenseForm() }
    }
}
