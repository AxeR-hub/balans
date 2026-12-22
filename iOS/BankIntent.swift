import Foundation
import AppIntents

struct BankIntent: AppIntent {
    static var title: LocalizedStringResource { "Разобрать банковское сообщение" }
    static var openAppWhenRun: Bool { true }
    static var authenticationPolicy: IntentAuthenticationPolicy {
        .requiresLocalDeviceAuthentication
    }

    @Parameter(title: "Текст сообщения")
    var text: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let cents = BankDraft.amount(in: text) else {
            return .result(dialog: "Не удалось определить сумму. Введите её вручную в приложении «Баланс».")
        }
        guard ImportInbox.shared.offer(cents: cents) else {
            return .result(dialog: "Уже открыт другой черновик. Завершите его проверку и повторите команду.")
        }
        return .result(dialog: "Проверьте сумму в черновике и подтвердите операцию в приложении «Баланс».")
    }
}
