import XCTest
@testable import ExpenseCore

final class ExpenseToolsTests: XCTestCase {
    private let tools = ExpenseTools(currencyCode: "INR")
    private let today = Day("2026-12-30")!
    private let lunch = Expense(title: "Lunch", amount: 250, category: .food, day: Day("2026-12-28")!)
    private let train = Expense(title: "Train", amount: 1200, category: .travel, day: Day("2026-12-29")!)
    private let dinner = Expense(title: "Dinner", amount: 400, category: .food, day: Day("2026-11-30")!)

    private var book: ExpenseBook { ExpenseBook(expenses: [lunch, train, dinner]) }

    private func run(_ name: String, _ json: String) throws -> ToolOutcome {
        try tools.run(name: name, arguments: Data(json.utf8), on: book, today: today)
    }

    private func answer(_ name: String, _ json: String) throws -> [String: Any] {
        guard case .answer(let text) = try run(name, json) else {
            XCTFail("\(name) should answer without a confirmation")
            return [:]
        }
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }

    func testListIsNewestFirstAndIncludesBothEnds() throws {
        let result = try answer("list_expenses", #"{"from":"2026-12-28","to":"2026-12-29"}"#)
        let titles = (result["expenses"] as? [[String: Any]])?.compactMap { $0["title"] as? String }
        XCTAssertEqual(titles, ["Train", "Lunch"])
        XCTAssertEqual(result["currency"] as? String, "INR")
    }

    func testLongListKeepsTheFullTotal() throws {
        let many = ExpenseBook(expenses: (0..<150).map { _ in
            Expense(title: "Tea", amount: 10, category: .food, day: today)
        })
        guard case .answer(let text) = try tools.run(name: "list_expenses", arguments: Data("{}".utf8), on: many,
                                                     today: today) else { return XCTFail("expected an answer") }
        let result = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
        XCTAssertEqual((result["expenses"] as? [Any])?.count, ExpenseTools.maxListed)
        XCTAssertEqual(result["count"] as? Int, 150)
        XCTAssertEqual(result["total"] as? Int, 1500)
        XCTAssertNotNil(result["note"])
    }

    func testSummaryGroupsByCategoryLargestFirst() throws {
        let result = try answer("spending_summary", "{}")
        let lines = try XCTUnwrap(result["byCategory"] as? [[String: Any]])
        XCTAssertEqual(lines.compactMap { $0["category"] as? String }, ["travel", "food"])
        XCTAssertEqual(lines.compactMap { $0["total"] as? Int }, [1200, 650])
        XCTAssertEqual(result["total"] as? Int, 1850)
    }

    func testAddAsksFirstAndFillsTheDefaults() throws {
        guard case .needsConfirmation(.add(let expense)) = try run("add_expense", #"{"title":" Tea ","amount":20.456}"#)
        else { return XCTFail("adding must ask first") }
        XCTAssertEqual(expense.title, "Tea")
        XCTAssertEqual(expense.amount, Decimal(string: "20.46"))
        XCTAssertEqual(expense.category, .other)
        XCTAssertEqual(expense.day, today)
    }

    func testDeleteAsksFirst() throws {
        XCTAssertEqual(try run("delete_expense", #"{"id":"\#(train.id.uuidString)"}"#),
                       .needsConfirmation(.delete(train)))
    }

    func testBadCallsExplainThemselves() {
        let cases: [(String, String, ToolError)] = [
            ("add_expense", #"{"amount":5}"#, .invalidArguments("The argument title is missing.")),
            ("add_expense", #"{"title":"Tea","amount":0}"#,
             .invalidArguments("amount must be more than 0 and at most 10000000.")),
            ("add_expense", #"{"title":"  ","amount":5}"#, .invalidArguments("title must have 1 to 80 characters.")),
            ("delete_expense", #"{"id":"nope"}"#, .notFound("nope")),
            ("drop_table", "{}", .unknownTool("drop_table")),
        ]
        for (name, json, expected) in cases {
            XCTAssertThrowsError(try run(name, json)) { XCTAssertEqual($0 as? ToolError, expected) }
        }
        XCTAssertThrowsError(try run("list_expenses", #"{"from":"2026-02-30"}"#)) { error in
            XCTAssertTrue(error.localizedDescription.contains("from"), error.localizedDescription)
        }
    }

    func testDayRejectsWhatIsNotADate() {
        for text in ["2026-13-01", "2026-02-29", "26-01-01", "2026-1-1", "2026/01/01", "", "2026-01-01T00:00"] {
            XCTAssertNil(Day(text), text)
        }
        XCTAssertEqual(Day("2028-02-29")?.description, "2028-02-29")
    }

    func testDayUsesTheGivenTimeZone() throws {
        let lateEvening = Date(timeIntervalSince1970: 1_798_655_400) // 2026-12-30 18:30 UTC
        XCTAssertEqual(Day(date: lateEvening, timeZone: TimeZone(identifier: "UTC")!).description, "2026-12-30")
        XCTAssertEqual(Day(date: lateEvening, timeZone: TimeZone(identifier: "Asia/Kolkata")!).description, "2026-12-31")
    }

    func testEveryToolInTheCatalogRuns() throws {
        let catalog = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(ToolCatalog.json.utf8)) as? [[String: Any]])
        XCTAssertEqual(catalog.count, 4)
        for tool in catalog {
            let name = try XCTUnwrap(tool["name"] as? String)
            do {
                _ = try run(name, "{}")
            } catch ToolError.unknownTool {
                XCTFail("The page would offer \(name), which the app cannot run")
            } catch {}
        }
    }

    func testBookSurvivesSaving() throws {
        XCTAssertEqual(try JSONDecoder().decode(ExpenseBook.self, from: JSONEncoder().encode(book)), book)
    }
}
