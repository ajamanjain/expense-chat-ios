import Foundation

/// The tools the model may call, in the shape AI Connect's `ToolSource.listTools` returns.
/// The app sends this list to the page, so a page published later never offers a tool an installed app lacks.
public enum ToolCatalog {
    public static let json = """
    [
      {
        "name": "list_expenses",
        "title": "List expenses",
        "description": "Lists the person's expenses, newest first, with their ids. Both dates are included. Leave a filter out to match everything.",
        "annotations": { "readOnlyHint": true },
        "inputSchema": {
          "type": "object",
          "properties": {
            "from": { "type": "string", "description": "First day, yyyy-MM-dd" },
            "to": { "type": "string", "description": "Last day, yyyy-MM-dd" },
            "category": { "type": "string", "enum": \(categories) }
          },
          "additionalProperties": false
        }
      },
      {
        "name": "spending_summary",
        "title": "Add up spending",
        "description": "Adds up spending in total and by category. Use it for any question about totals instead of adding amounts yourself.",
        "annotations": { "readOnlyHint": true },
        "inputSchema": {
          "type": "object",
          "properties": {
            "from": { "type": "string", "description": "First day, yyyy-MM-dd" },
            "to": { "type": "string", "description": "Last day, yyyy-MM-dd" },
            "category": { "type": "string", "enum": \(categories) }
          },
          "additionalProperties": false
        }
      },
      {
        "name": "add_expense",
        "title": "Add an expense",
        "description": "Adds one expense. The app asks the person to confirm before it saves.",
        "annotations": { "readOnlyHint": false, "destructiveHint": false },
        "inputSchema": {
          "type": "object",
          "properties": {
            "title": { "type": "string", "description": "What it was for, up to 80 characters" },
            "amount": { "type": "number", "description": "More than 0, in the app's currency" },
            "category": { "type": "string", "enum": \(categories) },
            "date": { "type": "string", "description": "yyyy-MM-dd, today when left out" }
          },
          "required": ["title", "amount"],
          "additionalProperties": false
        }
      },
      {
        "name": "delete_expense",
        "title": "Delete an expense",
        "description": "Deletes one expense by its id from list_expenses. The app asks the person to confirm before it deletes.",
        "annotations": { "readOnlyHint": false, "destructiveHint": true },
        "inputSchema": {
          "type": "object",
          "properties": { "id": { "type": "string" } },
          "required": ["id"],
          "additionalProperties": false
        }
      }
    ]
    """

    private static var categories: String {
        "[" + ExpenseCategory.allCases.map { "\"\($0.rawValue)\"" }.joined(separator: ", ") + "]"
    }
}
