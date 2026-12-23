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

    var importDraftID: UUID?
    var category: String = "Прочее"

    init(cents: Int64, note: String, category: String = "Прочее") {
        self.category = category
        self.cents = cents
        self.note = note
        date = Date()
    }
}

@Model
final class LocalGoal {
    var name: String
    var target: Int64
    var saved: Int64

    init(name: String, target: Int64, saved: Int64) {
        self.name = name
        self.target = target
        self.saved = saved
    }
}

@main
struct BalanceApp: App {
    var body: some Scene {
        WindowGroup {
            BalanceRoot()
                .preferredColorScheme(.dark)
                .tint(Color(red: 0.13, green: 0.85, blue: 0.62))
        }
        .modelContainer(for: [LocalAccount.self, LocalExpense.self, LocalGoal.self])
    }
}

private struct BalanceRoot: View {
    @Environment(\.modelContext) private var context
    @Query private var accounts: [LocalAccount]
    @State private var amount = ""
    @State private var warning = ""
    private let graphite = Color(red: 0.07, green: 0.08, blue: 0.10)

    var body: some View {
        if accounts.isEmpty {
            NavigationStack {
                Form {
                    Section("Начальный остаток") {
                        TextField("Сумма в BYN", text: $amount)
                            .keyboardType(.decimalPad)
                            .accessibilityIdentifier("amount")
                        if !warning.isEmpty {
                            Text(warning).foregroundStyle(.orange)
                        }
                        Button("Создать счёт", action: createAccount)
                            .disabled(amount.isEmpty)
                            .accessibilityIdentifier("save")
                    }
                }
                .scrollContentBackground(.hidden)
                .background(graphite)
                .navigationTitle("Баланс")
            }
        } else {
            TabView {
                NavigationStack { Overview() }
                    .tabItem { Label("Обзор", systemImage: "house.fill") }
                NavigationStack { OperationsView() }
                    .tabItem { Label("Операции", systemImage: "arrow.left.arrow.right") }
                NavigationStack { AnalyticsView() }
                    .tabItem { Label("Аналитика", systemImage: "chart.bar.fill") }
                NavigationStack { GoalsView() }
                    .tabItem { Label("Цели", systemImage: "target") }
                NavigationStack { MoreView() }
                    .tabItem { Label("Ещё", systemImage: "ellipsis") }
            }
            .background(graphite)
            .safeAreaInset(edge: .top) {
                PendingImport(inbox: ImportInbox.shared)
            }
        }
    }

    private func createAccount() {
        guard accounts.isEmpty else { return }
        guard let cents = try? BYN.parse(amount) else {
            warning = "Проверьте сумму. Пример — 12,50"
            return
        }
        context.insert(LocalAccount(opening: cents))
        do {
            try context.save()
            amount = ""
            warning = ""
        } catch {
            context.rollback()
            warning = "Счёт не сохранён. Повторите попытку."
        }
    }
}
