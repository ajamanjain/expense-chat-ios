import ExpenseCore
import Observation

/// Asks the person before a change from the chat is written.
/// The question is a native alert, so no script on the page can answer it.
@MainActor
@Observable
final class ChangeConfirmer {
    private(set) var pending: ProposedChange?
    private var callId: String?
    private var continuation: CheckedContinuation<Bool, Never>?

    func confirm(_ change: ProposedChange, callId: String) async -> Bool {
        answer(false)
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            self.callId = callId
            pending = change
        }
    }

    func answer(_ approved: Bool) {
        let waiting = continuation
        continuation = nil
        callId = nil
        pending = nil
        waiting?.resume(returning: approved)
    }

    /// Stop was tapped in the chat while the alert was open.
    func cancel(callId: String) {
        if self.callId == callId {
            answer(false)
        }
    }
}
