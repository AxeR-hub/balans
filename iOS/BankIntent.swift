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
        guard let accepted = ImportInbox.shared.offer(message: text) else {
            return .result(dialog: "Не удалось определить сумму. Введите её вручную в приложении «Баланс».")
        }
        guard accepted else {
            return .result(dialog: "Черновик не принят. Разблокируйте устройство, проверьте очередь и повторите команду.")
        }
        return .result(dialog: "Черновик в очереди «Баланса». Проверьте его перед сохранением.")
    }
}


struct WalletAmountIntent: AppIntent {
    static var title: LocalizedStringResource { "Проверить сумму покупки" }
    static var openAppWhenRun: Bool { true }
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresLocalDeviceAuthentication }

    @Parameter(title: "Сумма с валютой, например 31.21 Br")
    var amount: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let cents = BankDraft.labeledAmount(amount) else {
            return .result(dialog: "Нужна положительная сумма в BYN или Br. Проверьте валюту покупки.")
        }
        guard ImportInbox.shared.offer(cents: cents) else {
            return .result(dialog: "Черновик не принят. Разблокируйте устройство, проверьте очередь и повторите команду.")
        }
        return .result(dialog: "Черновик в очереди «Баланса». Проверьте его перед сохранением.")
    }
}
