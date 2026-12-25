import SwiftUI
import SwiftData

struct GoalsView: View {
    @Query(sort: \LocalGoal.name) private var goals: [LocalGoal]
    @State private var draft: GoalDraft?
    private let gold = Color(red: 0.86, green: 0.65, blue: 0.21)

    var body: some View {
        List {
            Section {
                Button { draft = GoalDraft(goal: nil) } label: {
                    Label("Создать цель", systemImage: "plus.circle.fill")
                }
            } footer: {
                Text("Отложенные деньги уменьшают доступную сумму на день. Баланс счетов остаётся прежним.")
            }
            ForEach(goals) { goal in
                Button { draft = GoalDraft(goal: goal) } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        Label {
                            Text(goal.name).font(.headline)
                        } icon: {
                            Image(systemName: goal.saved >= goal.target ? "checkmark.seal.fill" : "star.fill")
                                .foregroundStyle(gold)
                        }
                        ProgressView(value: min(1, max(0, Double(goal.saved) / Double(max(1, goal.target)))))
                            .tint(gold)
                        Text("\(BYN.format(goal.saved)) из \(BYN.format(goal.target))")
                            .font(.subheadline.monospacedDigit())
                        Text(goal.saved >= goal.target ? "Цель достигнута" : "Изменить накопления")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Изменить отложенную сумму")
            }
        }
        .navigationTitle("Цели")
        .sheet(item: $draft) { item in
            GoalEditor(goal: item.goal)
        }
    }
}

private struct GoalDraft: Identifiable {
    let id = UUID()
    let goal: LocalGoal?
}

private struct GoalEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let goal: LocalGoal?
    @State private var name = ""
    @State private var target = ""
    @State private var saved = ""
    @State private var message: String?
    @State private var completed = false

    init(goal: LocalGoal?) {
        self.goal = goal
        if let goal {
            let cents = goal.saved % 100
            _saved = State(initialValue: "\(goal.saved / 100),\(cents < 10 ? "0" : "")\(cents)")
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let goal {
                    Section {
                        Text(goal.name)
                        LabeledContent("Цель", value: BYN.format(goal.target))
                    }
                } else {
                    Section("Новая цель") {
                        TextField("Название", text: $name)
                        TextField("Нужно, BYN", text: $target).keyboardType(.decimalPad)
                    }
                }
                Section {
                    TextField("Отложено, BYN", text: $saved).keyboardType(.decimalPad)
                } footer: {
                    Text("Укажите всю накопленную сумму, включая предыдущие взносы.")
                }
                if let message {
                    Text(message).foregroundStyle(.red)
                }
                Button("Сохранить", action: save).disabled(completed)
            }
            .navigationTitle(goal == nil ? "Новая цель" : "Накопления")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
            }
        }
    }

    private func save() {
        guard !completed else { return }
        let title = (goal?.name ?? name).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else {
            message = "Укажите название цели."
            return
        }
        guard let limit = goal?.target ?? (try? BYN.parse(target)), limit > 0 else {
            message = "Укажите сумму цели больше нуля."
            return
        }
        let input = saved.trimmingCharacters(in: .whitespacesAndNewlines)
        let amount: Int64?
        if input == "0" || input == "0,00" || input == "0.00" || (goal == nil && input.isEmpty) {
            amount = 0
        } else {
            amount = try? BYN.parse(input)
        }
        guard let amount, amount >= 0, amount <= limit else {
            message = "Введите сумму от нуля до \(BYN.format(limit))."
            return
        }
        guard !context.hasChanges else {
            message = "Есть несохранённые изменения. Повторите попытку через несколько секунд."
            return
        }
        if let goal {
            goal.saved = amount
        } else {
            context.insert(LocalGoal(name: title, target: limit, saved: amount))
        }
        do {
            try context.save()
            completed = true
            dismiss()
        } catch {
            context.rollback()
            message = "Не удалось сохранить цель. Повторите попытку."
        }
    }
}
