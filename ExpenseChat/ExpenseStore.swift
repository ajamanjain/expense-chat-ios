import ExpenseCore
import Foundation
import Observation

/// Holds the expenses and saves them to a file that stays on the device.
@MainActor
@Observable
final class ExpenseStore {
    private(set) var book: ExpenseBook
    private(set) var saveError: String?

    let currencyCode = Locale.current.currency?.identifier ?? "USD"
    private let file: URL

    init(file: URL = .applicationSupportDirectory.appending(path: "expenses.json")) {
        self.file = file
        do {
            book = try JSONDecoder().decode(ExpenseBook.self, from: Data(contentsOf: file))
        } catch CocoaError.fileReadNoSuchFile {
            book = ExpenseBook()
        } catch {
            // Keep a file this version cannot read, so the next save does not replace it.
            try? FileManager.default.moveItem(
                at: file, to: file.appendingPathExtension("unreadable-\(Int(Date.now.timeIntervalSince1970))"))
            book = ExpenseBook()
        }
    }

    func add(_ expense: Expense) {
        book.add(expense)
        save()
    }

    func remove(id: UUID) {
        book.remove(id: id)
        save()
    }

    func apply(_ change: ProposedChange) {
        switch change {
        case .add(let expense): add(expense)
        case .delete(let expense): remove(id: expense.id)
        }
    }

    func formatted(_ amount: Decimal) -> String {
        amount.formatted(.currency(code: currencyCode))
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(book).write(to: file, options: [.atomic, .completeFileProtection])
            saveError = nil
        } catch {
            saveError = error.localizedDescription
        }
    }
}
