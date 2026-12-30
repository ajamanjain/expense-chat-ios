import ExpenseCore
import Foundation
import WebKit

/// Answers the messages docs/chat.js posts to `webkit.messageHandlers.expenses`.
@MainActor
final class ChatBridge: NSObject, WKScriptMessageHandlerWithReply {
    static let handlerName = "expenses"

    private let store: ExpenseStore
    private let confirmer: ChangeConfirmer
    private let page: URL

    init(store: ExpenseStore, confirmer: ChangeConfirmer, page: URL) {
        self.store = store
        self.confirmer = confirmer
        self.page = page
    }

    func userContentController(_ controller: WKUserContentController,
                               didReceive message: WKScriptMessage) async -> (Any?, String?) {
        // OpenRouter's sign in loads in this same web view and sees this handler too, so check who is asking.
        guard message.frameInfo.isMainFrame, message.frameInfo.securityOrigin.matches(page) else {
            return (nil, "This page may not read expenses.")
        }
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else {
            return (nil, "Unknown message.")
        }
        switch type {
        case "list":
            return (ToolCatalog.json, nil)
        case "cancel":
            confirmer.cancel(callId: body["callId"] as? String ?? "")
            return (nil, nil)
        case "call":
            do {
                return (try await call(body), nil)
            } catch {
                return (nil, error.localizedDescription)
            }
        default:
            return (nil, "Unknown message.")
        }
    }

    private func call(_ body: [String: Any]) async throws -> String {
        let outcome = try ExpenseTools(currencyCode: store.currencyCode).run(
            name: body["name"] as? String ?? "",
            arguments: Data((body["arguments"] as? String ?? "{}").utf8),
            on: store.book,
            today: Day(date: .now))
        switch outcome {
        case .answer(let text):
            return text
        case .needsConfirmation(let change):
            guard await confirmer.confirm(change, callId: body["callId"] as? String ?? "") else {
                return "The person declined. Nothing was changed. Do not try again unless they ask."
            }
            store.apply(change)
            return store.saveError.map { "The change could not be saved: \($0)" } ?? "Done."
        }
    }
}

private extension WKSecurityOrigin {
    func matches(_ url: URL) -> Bool {
        let defaultPort = url.scheme == "https" ? 443 : 80
        return self.protocol == url.scheme && host == url.host()
            && (port == 0 ? defaultPort : port) == (url.port ?? defaultPort)
    }
}
