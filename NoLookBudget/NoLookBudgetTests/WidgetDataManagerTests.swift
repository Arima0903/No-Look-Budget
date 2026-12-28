import XCTest
import SwiftData
@testable import NoLookBudget

/// ウィジェット用スナップショットの集計ロジックを検証する
@MainActor
final class WidgetDataManagerTests: XCTestCase {

    var container: ModelContainer!
    var context: ModelContext!

    override func setUpWithError() throws {
        container = SharedModelContainer.createInMemoryContainer()
        context = container.mainContext
    }

    /// カテゴリ残額は累計ではなく当月の通常支出だけで計算されるべき
    func test_makeSnapshot_usesOnlyCurrentMonthRegularExpenses() throws {
        // spentAmount には前月以前からの累計が入っている想定
        let food = ItemCategory(name: "食費", totalAmount: 40_000, spentAmount: 99_000, orderIndex: 0)
        context.insert(food)
        let lastMonth = Calendar.current.date(byAdding: .month, value: -1, to: Date())!
        context.insert(ExpenseTransaction(amount: 10_000, categoryId: food.id))
        context.insert(ExpenseTransaction(date: lastMonth, amount: 5_000, categoryId: food.id))
        context.insert(ExpenseTransaction(amount: 3_000, categoryId: food.id, isIOU: true))
        context.insert(ExpenseTransaction(amount: 2_000, categoryId: food.id, isIncome: true))
        context.insert(ExpenseTransaction(amount: 1_000, categoryId: food.id, isFixedCost: true))
        try context.save()

        let snapshot = WidgetDataManager.makeSnapshot(context: context)

        let category = try XCTUnwrap(snapshot.categories.first)
        XCTAssertEqual(category.remainingAmount, 30_000)
        XCTAssertEqual(category.ratio, 0.25, accuracy: 0.0001)
    }

    /// 手取り総額と、固定費・貯金込みの使用済み額が計算されるべき
    func test_makeSnapshot_includesFixedCostsInBudgetSpent() throws {
        context.insert(Budget(month: Date(), totalAmount: 100_000, spentAmount: 20_000, incomeAmount: 250_000))
        try context.save()

        let snapshot = WidgetDataManager.makeSnapshot(context: context)

        XCTAssertEqual(snapshot.budgetTotal, 250_000)
        XCTAssertEqual(snapshot.budgetSpent, 170_000)
    }

    /// 「その他」カテゴリはウィジェットに表示しない
    func test_makeSnapshot_excludesOtherCategory() throws {
        context.insert(ItemCategory(name: "食費", orderIndex: 0))
        context.insert(ItemCategory(name: "その他", orderIndex: 1))
        try context.save()

        let snapshot = WidgetDataManager.makeSnapshot(context: context)

        XCTAssertEqual(snapshot.categories.map(\.name), ["食費"])
    }
}
