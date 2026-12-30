import SwiftUI

@main
struct ExpenseChatApp: App {
    @State private var store = ExpenseStore()

    var body: some Scene {
        WindowGroup {
            TabView {
                ExpenseListView()
                    .tabItem { Label("Expenses", systemImage: "list.bullet.rectangle") }
                ChatView(store: store)
                    .tabItem { Label("Ask", systemImage: "bubble.left.and.text.bubble.right") }
            }
            .environment(store)
        }
    }
}
