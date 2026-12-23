import SwiftUI
import Security

struct ExpenseDraft: Codable, Identifiable {
    let id: UUID
    let cents: Int64
    let purchase: BankDraft.Purchase?
    var currency: String { purchase?.currency ?? "BYN" }
}

// The app process owns all writes. Never share this store with an extension.
private struct DraftStore {
    enum StorageError: Error { case unavailable }
    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: (Bundle.main.bundleIdentifier ?? "balance") + ".import-inbox",
         kSecAttrAccount as String: "expense-drafts-v1",
         kSecAttrSynchronizable as String: false]
    }

    func load() throws -> [ExpenseDraft] {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return [] }
        guard status == errSecSuccess, let data = result as? Data else {
            throw StorageError.unavailable
        }
        return try JSONDecoder().decode([ExpenseDraft].self, from: data)
    }

    func save(_ drafts: [ExpenseDraft]) throws {
        if drafts.isEmpty {
            let status = SecItemDelete(query as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
                throw StorageError.unavailable
            }
            return
        }
        let data = try JSONEncoder().encode(drafts)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            let item = query.merging(attributes) { _, new in new }
            guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else {
                throw StorageError.unavailable
            }
        } else if status != errSecSuccess {
            throw StorageError.unavailable
        }
    }
}

@MainActor
final class ImportInbox: ObservableObject {
    static let shared = ImportInbox()
    private let store = DraftStore()
    @Published private(set) var queue: [ExpenseDraft] = []
    @Published private(set) var unavailable = false

    private init() { reload() }

    func reload() {
        do {
            queue = try store.load()
            unavailable = false
        } catch {
            unavailable = true
        }
    }

    func offer(message: String) -> Bool? {
        if let purchase = BankDraft.purchase(in: message) {
            return append(ExpenseDraft(id: UUID(), cents: purchase.cents, purchase: purchase))
        }
        guard let cents = BankDraft.amount(in: message) else { return nil }
        return offer(cents: cents)
    }

    func offer(cents: Int64) -> Bool {
        guard cents > 0 else { return false }
        return append(ExpenseDraft(id: UUID(), cents: cents, purchase: nil))
    }

    private func append(_ draft: ExpenseDraft) -> Bool {
        reload()
        guard !unavailable, queue.count < 16 else { return false }
        return persist(queue + [draft])
    }

    #if DEBUG
    private var simulateCleanupFailure = ProcessInfo.processInfo.arguments.contains("-testQueueCleanupFailure")
    #endif

    func finish(id: UUID) -> Bool {
        reload()
        guard !unavailable else { return false }
        guard queue.first?.id == id else { return !queue.contains { $0.id == id } }
        #if DEBUG
        if simulateCleanupFailure {
            simulateCleanupFailure = false
            return false
        }
        #endif
        return persist(Array(queue.dropFirst()))
    }

    private func persist(_ next: [ExpenseDraft]) -> Bool {
        do {
            try store.save(next)
            queue = next
            unavailable = false
            return true
        } catch {
            unavailable = true
            return false
        }
    }
}

struct PendingImport: View {
    @ObservedObject var inbox: ImportInbox
    @Environment(\.scenePhase) private var phase
    @State private var reviewing: ExpenseDraft?

    var body: some View {
        VStack(spacing: 0) {
            if inbox.unavailable {
                Button("Очередь недоступна. Повторить чтение") { inbox.reload() }
            } else if let draft = inbox.queue.first {
                Button { reviewing = draft } label: {
                    Label("Черновики (\(inbox.queue.count)) · " + BYN.format(draft.cents) + " " + draft.currency,
                          systemImage: "tray.and.arrow.down.fill")
                        .font(.subheadline.bold()).padding(12)
                        .frame(maxWidth: .infinity)
                        .background(.regularMaterial)
                }
                .accessibilityIdentifier("reviewImport")
            }
        }
        .onChange(of: phase) { _, value in if value == .active { inbox.reload() } }
        .sheet(item: $reviewing) { draft in
            ExpenseForm(imported: draft).interactiveDismissDisabled()
        }
    }
}
