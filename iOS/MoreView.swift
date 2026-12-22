import SwiftUI
import Combine
import SwiftData

struct MoreView: View {
    @AppStorage("payday") private var payday = 0

    var body: some View {
        Form {
            Section {
                Picker("День зарплаты", selection: $payday) {
                    Text("Не указан").tag(0)
                    ForEach(1...31, id: \.self) { Text("\($0)").tag($0) }
                }
                NavigationLink("Расчёт до зарплаты") { SpendingPlan() }
            } header: {
                Text("Планирование")
            } footer: {
                Text("В коротком месяце используем последний день. Зарплата не зачисляется автоматически.")
            }
            Section("Счёт") {
                LabeledContent("Валюта", value: "BYN")
                LabeledContent("Хранилище", value: "На устройстве")
                Text("Экспериментальная версия. Используйте учебные данные. Удаление приложения может привести к потере записей.")
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Ещё")
    }
}

struct SpendingPlan: View {
    var body: some View {
        Form {
            Section("До следующей зарплаты") {
                DailyAllowance()
                Text("Из остатка вычитаем накопленное по целям. Делим на календарные дни, включая сегодня, до дня зарплаты. Будущие платежи пока не учитываются.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("План расходов")
    }
}

struct DailyAllowance: View {
    @Query private var accounts: [LocalAccount]
    @Query private var expenses: [LocalExpense]
    @Query private var goals: [LocalGoal]
    @AppStorage("payday") private var payday = 0
    @Environment(\.scenePhase) private var phase
    @State private var today = Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if payday == 0 {
                Text("Укажите день зарплаты во вкладке «Ещё»")
            } else if let result = estimate() {
                Text(result).monospacedDigit().font(.headline)
                Text("После резервов целей, без будущих платежей").font(.caption)
            } else {
                Text("Проверьте суммы и день зарплаты")
            }
        }
        .onChange(of: phase) { _, value in if value == .active { today = Date() } }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in today = Date() }
    }

    private func estimate() -> String? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Minsk") ?? .current
        guard let account = accounts.first,
              let balance = try? BYN.remaining(opening: account.opening, expenses: expenses.map(\.cents)),
              let reserve = try? goals.reduce(Int64(0), { try addCents($0, $1.saved) }),
              let period = try? Budget.period(at: today, payday: payday, calendar: calendar),
              let plan = try? Budget.plan(balance: balance, reserved: reserve, unpaid: 0,
                  today: today, nextPayday: period.upperBound, calendar: calendar) else { return nil }
        if plan.deficit > 0 { return "Не хватает \(BYN.format(plan.deficit)) BYN" }
        return "\(BYN.format(plan.daily)) BYN в день"
    }
}
