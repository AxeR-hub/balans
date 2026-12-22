import SwiftUI
import SwiftData

@Model
final class LocalAccount {
    var opening: Int64
    init(opening: Int64) { self.opening = opening }
}

@Model
final class LocalExpense {
    var cents: Int64
    var date: Date
    var note: String

    init(cents: Int64, note: String) {
        self.cents = cents
        self.note = note
        date = Date()
    }
}

@main
struct BalanceApp: App {
    var body: some Scene {
        WindowGroup {
            Overview()
                .preferredColorScheme(.dark)
                .tint(Color(red: 0.13, green: 0.85, blue: 0.62))
        }
        .modelContainer(for: [LocalAccount.self, LocalExpense.self])
    }
}

struct Overview: View {
    @Environment(\.modelContext) private var context
    @Query private var accounts: [LocalAccount]
    @Query(sort: \LocalExpense.date, order: .reverse) private var expenses: [LocalExpense]
    @State private var amount = ""
    @State private var note = ""
    @State private var warning = ""
    @FocusState private var editing: Bool

    var body: some View {
        NavigationStack {
            List {
                if let account = accounts.first {
                    Section("Мой счёт · BYN") {
                        if let total = try? BYN.remaining(opening: account.opening, expenses: expenses.map(\.cents)) {
                            Text("\(BYN.format(total)) BYN")
                                .accessibilityIdentifier("balance")
                                .font(.largeTitle.bold()).monospacedDigit()
                                .foregroundStyle(.tint)
                        } else {
                            Text("Не удалось вычислить остаток")
                        }
                    }
                }
                Section(accounts.isEmpty ? "Начальный остаток" : "Новый расход") {
                    TextField("Сумма в BYN", text: $amount)
                        .accessibilityIdentifier("amount")
                        .keyboardType(.decimalPad)
                        .focused($editing)
                    if !accounts.isEmpty {
                        TextField("Описание (необязательно)", text: $note)
                    }
                    if !warning.isEmpty {
                        Text(warning).foregroundStyle(.orange)
                    }
                    Button(accounts.isEmpty ? "Создать счёт" : "Добавить расход", action: save)
                        .accessibilityIdentifier("save")
                        .disabled(amount.isEmpty)
                }
                if !accounts.isEmpty {
                    Section("История") {
                        if expenses.isEmpty { Text("Расходов пока нет").foregroundStyle(.secondary) }
                        ForEach(expenses) { item in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(item.note.isEmpty ? "Расход" : item.note)
                                    Text(item.date, format: .dateTime.day().month().year().hour().minute())
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("−\(BYN.format(item.cents)) BYN").monospacedDigit()
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollContentBackground(.hidden)
            .background(Color(red: 0.07, green: 0.08, blue: 0.10))
            .navigationTitle("Обзор")
        }
    }

    private func save() {
        guard let cents = try? BYN.parse(amount) else {
            warning = "Проверьте сумму. Пример — 12,50"
            return
        }
        if let account = accounts.first {
            guard cents > 0 else {
                warning = "Расход должен быть больше нуля"
                return
            }
            guard (try? BYN.remaining(opening: account.opening, expenses: expenses.map(\.cents) + [cents])) != nil else {
                warning = "Невозможно рассчитать остаток с этой суммой"
                return
            }
            context.insert(LocalExpense(cents: cents, note: note.trimmingCharacters(in: .whitespacesAndNewlines)))
        } else {
            context.insert(LocalAccount(opening: cents))
        }
        do {
            try context.save()
            amount = ""
            note = ""
            warning = ""
            editing = false
        } catch {
            context.rollback()
            warning = "Запись не сохранена. Повторите попытку."
        }
    }
}
