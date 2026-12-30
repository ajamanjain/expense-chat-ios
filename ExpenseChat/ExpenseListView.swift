import ExpenseCore
import SwiftUI

struct ExpenseListView: View {
    @Environment(ExpenseStore.self) private var store
    @State private var isAdding = false

    var body: some View {
        NavigationStack {
            List {
                if let error = store.saveError {
                    Label("Not saved: \(error)", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                }
                ForEach(store.book.matching()) { expense in
                    ExpenseRow(expense: expense, amount: store.formatted(expense.amount))
                        .swipeActions {
                            Button("Delete", role: .destructive) { store.remove(id: expense.id) }
                        }
                }
            }
            .overlay {
                if store.book.expenses.isEmpty {
                    ContentUnavailableView("No expenses yet", systemImage: "tray",
                                           description: Text("Add one here, or ask the chat to add it."))
                }
            }
            .navigationTitle("Expenses")
            .toolbar {
                Button("Add", systemImage: "plus") { isAdding = true }
            }
            .sheet(isPresented: $isAdding) { AddExpenseView() }
        }
    }
}

private struct ExpenseRow: View {
    let expense: Expense
    let amount: String

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(expense.title)
                Text("\(expense.category.rawValue.capitalized) · \(expense.day.description)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(amount).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

private struct AddExpenseView: View {
    @Environment(ExpenseStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var amount: Decimal?
    @State private var category = ExpenseCategory.food
    @State private var date = Date.now

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                TextField("What was it for?", text: $title)
                TextField("Amount", value: $amount, format: .number.precision(.fractionLength(0...2)))
                    .keyboardType(.decimalPad)
                Picker("Category", selection: $category) {
                    ForEach(ExpenseCategory.allCases, id: \.self) { Text($0.rawValue.capitalized) }
                }
                DatePicker("Date", selection: $date, displayedComponents: .date)
            }
            .navigationTitle("New expense")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.add(Expense(title: trimmedTitle, amount: amount ?? 0, category: category,
                                          day: Day(date: date)))
                        dismiss()
                    }
                    .disabled(trimmedTitle.isEmpty || (amount ?? 0) <= 0)
                }
            }
        }
    }
}
