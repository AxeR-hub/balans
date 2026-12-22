import SwiftUI

@MainActor
final class ImportInbox: ObservableObject {
    static let shared = ImportInbox()
    @Published private(set) var pending: Int64?

    func offer(cents: Int64) -> Bool {
        guard cents > 0, pending == nil else { return false }
        pending = cents
        return true
    }

    func clear() { pending = nil }
}

struct PendingImport: View {
    @ObservedObject var inbox: ImportInbox
    @State private var reviewing = false

    var body: some View {
        if let cents = inbox.pending {
            Button {
                reviewing = true
            } label: {
                Label("Проверить черновик · " + BYN.format(cents) + " BYN",
                      systemImage: "tray.and.arrow.down.fill")
                    .font(.subheadline.bold()).padding(12)
                    .frame(maxWidth: .infinity)
                    .background(.regularMaterial)
            }
            .accessibilityIdentifier("reviewImport")
            .sheet(isPresented: $reviewing, onDismiss: { inbox.clear() }) {
                ExpenseForm(imported: cents)
                    .interactiveDismissDisabled()
            }
        }
    }
}
