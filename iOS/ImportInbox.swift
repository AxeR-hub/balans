import SwiftUI

struct ExpenseDraft {
    let cents: Int64
    let purchase: BankDraft.Purchase?
    var currency: String { purchase?.currency ?? "BYN" }
}

@MainActor
final class ImportInbox: ObservableObject {
    static let shared = ImportInbox()
    @Published private(set) var pending: ExpenseDraft?

    func offer(message: String) -> Bool? {
        if let purchase = BankDraft.purchase(in: message) {
            guard pending == nil else { return false }
            pending = ExpenseDraft(cents: purchase.cents, purchase: purchase)
            return true
        }
        guard let cents = BankDraft.amount(in: message) else { return nil }
        return offer(cents: cents)
    }

    func offer(cents: Int64) -> Bool {
        guard cents > 0, pending == nil else { return false }
        pending = ExpenseDraft(cents: cents, purchase: nil)
        return true
    }

    func clear() { pending = nil }
}

struct PendingImport: View {
    @ObservedObject var inbox: ImportInbox
    @State private var reviewing = false

    var body: some View {
        if let draft = inbox.pending {
            Button {
                reviewing = true
            } label: {
                Label("Проверить черновик · " + BYN.format(draft.cents) + " " + draft.currency,
                      systemImage: "tray.and.arrow.down.fill")
                    .font(.subheadline.bold()).padding(12)
                    .frame(maxWidth: .infinity)
                    .background(.regularMaterial)
            }
            .accessibilityIdentifier("reviewImport")
            .sheet(isPresented: $reviewing, onDismiss: { inbox.clear() }) {
                ExpenseForm(imported: draft)
                    .interactiveDismissDisabled()
            }
        }
    }
}
