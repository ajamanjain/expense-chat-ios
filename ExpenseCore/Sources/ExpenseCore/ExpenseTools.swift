import Foundation

/// A change the model asked for. Nothing is written until the person confirms it in the app.
public enum ProposedChange: Equatable, Sendable {
    case add(Expense)
    case delete(Expense)
}

public enum ToolOutcome: Equatable, Sendable {
    /// The tool only read. This text goes back to the model.
    case answer(String)
    /// The tool wants to write, so the app has to ask first.
    case needsConfirmation(ProposedChange)
}

/// Errors the model reads, so each one says how to fix the call.
public enum ToolError: Error, Equatable, LocalizedError {
    case unknownTool(String)
    case invalidArguments(String)
    case notFound(String)

    public var errorDescription: String? {
        switch self {
        case .unknownTool(let name): "There is no tool named \(name)."
        case .invalidArguments(let reason): reason
        case .notFound(let id): "No expense has the id \(id). Call list_expenses to get current ids."
        }
    }
}

/// Reads a tool call from the chat page and runs it on the expenses.
public struct ExpenseTools: Sendable {
    public static let maxListed = 100
    public static let maxAmount = Decimal(10_000_000)

    public let currencyCode: String

    public init(currencyCode: String) {
        self.currencyCode = currencyCode
    }

    public func run(name: String, arguments: Data, on book: ExpenseBook, today: Day) throws -> ToolOutcome {
        switch name {
        case "list_expenses":
            return .answer(try list(decode(Filter.self, from: arguments), in: book))
        case "spending_summary":
            return .answer(try summary(decode(Filter.self, from: arguments), of: book))
        case "add_expense":
            return .needsConfirmation(.add(try newExpense(decode(NewExpense.self, from: arguments), today: today)))
        case "delete_expense":
            let id = try decode(Reference.self, from: arguments).id
            guard let uuid = UUID(uuidString: id), let expense = book.expenses.first(where: { $0.id == uuid }) else {
                throw ToolError.notFound(id)
            }
            return .needsConfirmation(.delete(expense))
        default:
            throw ToolError.unknownTool(name)
        }
    }

    // MARK: - Arguments

    private struct Filter: Decodable {
        var from: Day?
        var to: Day?
        var category: ExpenseCategory?
    }

    private struct NewExpense: Decodable {
        var title: String
        var amount: Decimal
        var category: ExpenseCategory?
        var date: Day?
    }

    private struct Reference: Decodable {
        var id: String
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch let error as DecodingError {
            throw ToolError.invalidArguments(Self.explain(error))
        }
    }

    private static func explain(_ error: DecodingError) -> String {
        switch error {
        case .keyNotFound(let key, _):
            return "The argument \(key.stringValue) is missing."
        case .typeMismatch(_, let context), .valueNotFound(_, let context), .dataCorrupted(let context):
            let field = context.codingPath.last?.stringValue
            return field.map { "The argument \($0) is not valid. \(context.debugDescription)" }
                ?? "The arguments are not a JSON object."
        @unknown default:
            return "The arguments are not valid."
        }
    }

    private func newExpense(_ input: NewExpense, today: Day) throws -> Expense {
        let title = input.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title.count <= 80 else {
            throw ToolError.invalidArguments("title must have 1 to 80 characters.")
        }
        guard input.amount > 0, input.amount <= Self.maxAmount else {
            throw ToolError.invalidArguments("amount must be more than 0 and at most \(Self.maxAmount).")
        }
        return Expense(title: title, amount: input.amount.roundedToCents, category: input.category ?? .other,
                       day: input.date ?? today)
    }

    // MARK: - Answers

    private struct ListAnswer: Encodable {
        var currency: String
        var count: Int
        var total: Decimal
        var expenses: [Expense]
        var note: String?
    }

    private struct SummaryAnswer: Encodable {
        struct Line: Encodable {
            var category: ExpenseCategory
            var count: Int
            var total: Decimal
        }

        var currency: String
        var count: Int
        var total: Decimal
        var byCategory: [Line]
    }

    private func list(_ filter: Filter, in book: ExpenseBook) throws -> String {
        let found = book.matching(from: filter.from, to: filter.to, category: filter.category)
        let note = found.count > Self.maxListed
            ? "Only the newest \(Self.maxListed) are listed. count and total cover all of them." : nil
        return try encode(ListAnswer(currency: currencyCode, count: found.count, total: found.total,
                                     expenses: Array(found.prefix(Self.maxListed)), note: note))
    }

    private func summary(_ filter: Filter, of book: ExpenseBook) throws -> String {
        let found = book.matching(from: filter.from, to: filter.to, category: filter.category)
        let lines = Dictionary(grouping: found, by: \.category)
            .map { SummaryAnswer.Line(category: $0.key, count: $0.value.count, total: $0.value.total) }
            .sorted { ($0.total, $1.category.rawValue) > ($1.total, $0.category.rawValue) }
        return try encode(SummaryAnswer(currency: currencyCode, count: found.count, total: found.total,
                                        byCategory: lines))
    }

    private func encode<T: Encodable>(_ value: T) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return String(decoding: try encoder.encode(value), as: UTF8.self)
    }
}

extension Decimal {
    var roundedToCents: Decimal {
        var source = self
        var result = Decimal()
        NSDecimalRound(&result, &source, 2, .plain)
        return result
    }
}
