import SwiftUI
import SwiftData

struct MoreView: View {
    @AppStorage("payday") private var payday = 0

    @State private var demoMessage = ""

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
            Section("Команды и сообщения") {
                Text("В «Командах» найдите действие «Разобрать банковское сообщение». Передавайте только текст уведомления о покупке. Расход появится после вашего подтверждения.")
                Button("Проверить на примере") {
                    let sample = "OPLATA: 8.50 BYN KARTA #0000 DATA 01.05.2025 09:30:00 TEST MARKET>MINSK>BY MCC:5411 OSTATOK 900.00 BYN"
                    if ImportInbox.shared.offer(message: sample) == true {
                        demoMessage = "Пример на 8,50 BYN. Откройте черновик сверху и нажмите «Отмена», чтобы не менять баланс."
                    } else {
                        demoMessage = "Черновик не принят. Проверьте очередь и повторите."
                    }
                }
                .accessibilityIdentifier("demoImport")
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-testImportQueue") {
                    Button("Второй тестовый импорт") {
                        _ = ImportInbox.shared.offer(message: "OPLATA: 12.30 BYN KARTA #0000 DATA 01.05.2025 12:45:00 TEST CAFE>MINSK>BY MCC:5812 OSTATOK 887.70 BYN")
                    }
                    .accessibilityIdentifier("secondImport")
                }
                #endif
                if !demoMessage.isEmpty { Text(demoMessage).font(.footnote) }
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

    var body: some View {
        TimelineView(.everyMinute) { tick in
            VStack(alignment: .leading, spacing: 4) {
                if payday == 0 {
                    Text("Укажите день зарплаты во вкладке «Ещё»")
                } else if let result = estimate(at: tick.date) {
                    Text(result).monospacedDigit().font(.headline)
                    Text("После резервов целей, без будущих платежей").font(.caption)
                } else {
                    Text("Проверьте суммы и день зарплаты")
                }
            }
        }
        .id(phase)
    }

    private func estimate(at today: Date) -> String? {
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
