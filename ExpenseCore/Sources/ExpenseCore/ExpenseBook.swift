import Foundation

/// The expenses, and the questions the app and the chat ask about them.
public struct ExpenseBook: Codable, Equatable, Sendable {
    public private(set) var expenses: [Expense]

    public init(expenses: [Expense] = []) {
        self.expenses = expenses
    }

    public mutating func add(_ expense: Expense) {
        expenses.append(expense)
    }

    @discardableResult
    public mutating func remove(id: UUID) -> Expense? {
        guard let index = expenses.firstIndex(where: { $0.id == id }) else { return nil }
        return expenses.remove(at: index)
    }

    /// Newest first. Both ends of the range are included.
    public func matching(from: Day? = nil, to: Day? = nil, category: ExpenseCategory? = nil) -> [Expense] {
        expenses
            .filter { expense in
                (from.map { expense.day >= $0 } ?? true)
                    && (to.map { expense.day <= $0 } ?? true)
                    && (category.map { expense.category == $0 } ?? true)
            }
            .sorted { $0.day > $1.day }
    }
}

extension Sequence where Element == Expense {
    public var total: Decimal {
        reduce(Decimal(0)) { $0 + $1.amount }
    }
}
