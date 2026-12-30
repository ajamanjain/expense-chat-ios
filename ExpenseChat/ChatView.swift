import ExpenseCore
import SwiftUI

struct ChatView: View {
    let store: ExpenseStore
    @State private var confirmer = ChangeConfirmer()
    @State private var loadError: String?
    @State private var reloads = 0

    var body: some View {
        NavigationStack {
            ChatWebView(page: ChatPage.url, store: store, confirmer: confirmer, reloads: reloads,
                        loadError: $loadError)
                .overlay {
                    if let loadError {
                        ContentUnavailableView {
                            Label("The chat did not load", systemImage: "wifi.exclamationmark")
                        } description: {
                            Text(loadError)
                        } actions: {
                            Button("Try again") { reloads += 1 }
                        }
                        .background(.background)
                    }
                }
                .navigationTitle("Ask")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    Button("Reload chat", systemImage: "arrow.clockwise") { reloads += 1 }
                }
                .alert(alertTitle, isPresented: isConfirming, presenting: confirmer.pending) { change in
                    switch change {
                    case .add:
                        Button("Add") { confirmer.answer(true) }
                    case .delete:
                        Button("Delete", role: .destructive) { confirmer.answer(true) }
                    }
                    Button("Cancel", role: .cancel) { confirmer.answer(false) }
                } message: { change in
                    Text(describe(change))
                }
        }
    }

    // The buttons answer the question, so the alert closing by itself has nothing to do.
    private var isConfirming: Binding<Bool> {
        Binding(get: { confirmer.pending != nil }, set: { _ in })
    }

    private var alertTitle: LocalizedStringKey {
        if case .delete = confirmer.pending { "Delete this expense?" } else { "Add this expense?" }
    }

    private func describe(_ change: ProposedChange) -> String {
        switch change {
        case .add(let expense), .delete(let expense):
            "\(expense.title), \(store.formatted(expense.amount))\n"
                + "\(expense.category.rawValue.capitalized) · \(expense.day)"
        }
    }
}

enum ChatPage {
    /// CHAT_PAGE_URL in the scheme's environment points a debug build at a local server.
    static let url: URL = {
        #if DEBUG
        if let text = ProcessInfo.processInfo.environment["CHAT_PAGE_URL"], let url = URL(string: text) {
            return url
        }
        #endif
        return URL(string: "https://ajamanjain.github.io/expense-chat-ios/")!
    }()
}
