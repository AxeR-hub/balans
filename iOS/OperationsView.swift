import SwiftUI
import SwiftData

private func symbol(_ category: String) -> (String, Color) {
    switch category {
    case "Продукты": return ("cart.fill", emerald)
    case "Транспорт": return ("car.fill", .blue)
    case "Кафе": return ("cup.and.saucer.fill", .yellow)
    case "Дом": return ("house.fill", .pink)
    case "Здоровье": return ("heart.fill", .orange)
    default: return ("creditcard.fill", .purple)
    }
}

private let categories = ["Продукты", "Транспорт", "Кафе", "Дом", "Здоровье", "Прочее"]
private let emerald = Color(red: 0.18, green: 0.86, blue: 0.63)
private let graphite = Color(red: 0.07, green: 0.09, blue: 0.11)

struct OperationsView: View {
    @Query(sort: \LocalExpense.date, order: .reverse) private var expenses: [LocalExpense]
    @State private var search = ""
    @State private var category = "Все"
    @State private var adding = false

    private var results: [LocalExpense] {
        let term = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return expenses.filter { item in
            (category == "Все" || category == item.category) &&
            (term.isEmpty || (item.note.isEmpty ? "Расход" : item.note).localizedStandardContains(term)
             || item.category.localizedStandardContains(term)
             || BYN.format(item.cents).localizedStandardContains(term))
        }
    }

    var body: some View {
        let rows = results
        List {
            Picker("Категория", selection: $category) {
                ForEach(["Все"] + categories, id: \.self) { Text($0) }
            }
            if rows.isEmpty {
                ContentUnavailableView(expenses.isEmpty ? "Пока нет расходов" : "Ничего не найдено",
                                       systemImage: "list.bullet")
            }
            ForEach(rows) { item in
                HStack(spacing: 12) {
                    let icon = symbol(item.category)
                    Image(systemName: icon.0)
                        .foregroundStyle(icon.1)
                        .frame(width: 40, height: 40)
                        .background(icon.1.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.note.isEmpty ? "Расход" : item.note).font(.headline)
                        Text(item.category).foregroundStyle(.secondary)
                        Text(item.date, style: .date).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("−\(BYN.format(item.cents)) BYN").monospacedDigit()
                        .minimumScaleFactor(0.7)
                }
                .padding(.vertical, 4)
            }
        }
        .scrollContentBackground(.hidden)
        .background(graphite)
        .navigationTitle("Операции")
        .searchable(text: $search, prompt: "Описание, категория или сумма")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Добавить расход", systemImage: "plus") { adding = true }
            }
        }
        .tint(emerald)
        .environment(\.colorScheme, .dark)
        .sheet(isPresented: $adding) { ExpenseForm() }
    }
}

struct ExpenseForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var accounts: [LocalAccount]
    @Query private var expenses: [LocalExpense]
    @State private var amount = ""
    @State private var note = ""
    @State private var category = "Прочее"
    @State private var saving = false
    @State private var cleanupOnly = false
    @State private var problem: String?

    private let imported: ExpenseDraft?

    init(imported: ExpenseDraft? = nil) {
        self.imported = imported
        let initial = imported.flatMap { $0.currency == "BYN" ? BYN.format($0.cents) : nil }
        _amount = State(initialValue: initial ?? "")
        _note = State(initialValue: imported?.purchase?.merchant ?? "")
        _category = State(initialValue: imported?.purchase?.category ?? "Прочее")
    }

    private var cents: Int64? {
        guard let value = try? BYN.parse(amount), value > 0 else { return nil }
        return value
    }

    var body: some View {
        NavigationStack {
            Form {
                if cleanupOnly {
                    Text("Расход уже записан. Разблокируйте устройство и нажмите «Завершить», чтобы убрать черновик без повторного списания.")
                        .accessibilityIdentifier("cleanupNotice")
                } else if let imported {
                    if let purchase = imported.purchase {
                        Text("\(BYN.format(purchase.cents)) \(purchase.currency) · MCC \(purchase.mcc)")
                        Text(purchase.date.formatted(.dateTime.day().month().year().hour().minute().second()))
                        if purchase.currency != "BYN" {
                            Text("Введите фактическую сумму списания в BYN по выписке. Остаток счёта не является суммой покупки.")
                                .foregroundStyle(.orange)
                        }
                    }
                    Text("Сверьте покупку. Отмена удалит черновик.")
                    if let cents, expenses.contains(where: {
                        $0.cents == cents && abs($0.date.timeIntervalSince(imported.purchase?.date ?? Date())) < 600
                    }) {
                        Text("Есть похожий расход в пределах 10 минут от покупки. Проверьте, не повтор ли это.")
                            .foregroundStyle(.orange)
                    }
                }
                TextField("Сумма в BYN", text: $amount)
                    .keyboardType(.decimalPad)
                    .accessibilityIdentifier("amount")
                TextField("Описание", text: $note)
                    .accessibilityIdentifier("note")
                Picker("Категория", selection: $category) {
                    ForEach(categories, id: \.self) { Text($0) }
                }
                if !amount.isEmpty && cents == nil {
                    Text("Введите положительную сумму в BYN.").foregroundStyle(.orange)
                }
                if let problem { Text(problem).foregroundStyle(.orange) }
            }
            .disabled(cleanupOnly)
            .onAppear {
                if let id = imported?.id, expenses.contains(where: { $0.importDraftID == id }) {
                    cleanupOnly = true
                }
            }
            .scrollContentBackground(.hidden)
            .background(graphite)
            .navigationTitle(imported == nil ? "Новый расход" : "Проверка суммы")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if !cleanupOnly {
                        Button("Отмена") { finishDraft() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(cleanupOnly ? "Завершить" : "Сохранить") {
                        if cleanupOnly { finishDraft() } else { save() }
                    }
                        .disabled(saving || (!cleanupOnly && cents == nil))
                        .accessibilityIdentifier("save")
                }
            }
        }
        .tint(emerald)
        .preferredColorScheme(.dark)
    }

    private func finishDraft() {
        if let id = imported?.id, !ImportInbox.shared.finish(id: id) {
            saving = false
            problem = cleanupOnly ? nil : "Не удалось обновить очередь. Разблокируйте устройство и повторите."
            return
        }
        dismiss()
    }

    private func save() {
        guard !saving, let cents else { return }
        guard let account = accounts.first else {
            problem = "Сначала создайте счёт."
            return
        }
        saving = true
        do {
            if let id = imported?.id {
                // Recover if SwiftData committed but the process exited before dequeue.
                let request = FetchDescriptor<LocalExpense>()
                if try context.fetch(request).contains(where: { $0.importDraftID == id }) {
                    saving = false
                    cleanupOnly = true
                    finishDraft()
                    return
                }
            }
            _ = try BYN.remaining(opening: account.opening, expenses: expenses.map(\.cents) + [cents])
            let writer = context
            let entry = LocalExpense(cents: cents,
                                     note: note.trimmingCharacters(in: .whitespacesAndNewlines),
                                     category: category)
            if let date = imported?.purchase?.date { entry.date = date }
            entry.importDraftID = imported?.id
            writer.insert(entry)
            do {
                try writer.save()
            } catch {
                writer.rollback()
                throw error
            }
            cleanupOnly = imported != nil
            finishDraft()
        } catch {
            saving = false
            problem = "Не удалось сохранить расход. Проверьте сумму и повторите попытку."
        }
    }
}
