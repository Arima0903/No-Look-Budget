import XCTest
@testable import NoLookBudget

/// ホーム画面とウィジェットで共用する Budget の集計値を検証する
@MainActor
final class BudgetDisplayTests: XCTestCase {

    /// 手取りがある場合、固定費・貯金を使用済みに含めるべき
    func test_displayValues_includeFixedCostsAndSavings() {
        let budget = Budget(totalAmount: 100_000, spentAmount: 25_000, incomeAmount: 250_000)

        XCTAssertEqual(budget.displayTotal, 250_000)
        XCTAssertEqual(budget.fixedAndSavings, 150_000)
        XCTAssertEqual(budget.displaySpent, 175_000)
        XCTAssertEqual(budget.displaySpentRatio, 0.7, accuracy: 0.0001)
    }

    /// 手取り未設定の場合は予算総額を基準にするべき
    func test_displayValues_withoutIncome_useTotalAmount() {
        let budget = Budget(totalAmount: 100_000, spentAmount: 120_000)

        XCTAssertEqual(budget.displayTotal, 100_000)
        XCTAssertEqual(budget.fixedAndSavings, 0)
        XCTAssertEqual(budget.displaySpentRatio, 1.2, accuracy: 0.0001)
    }

    /// 予算が0円でもゼロ除算にならないべき
    func test_displaySpentRatio_withZeroTotal_isZero() {
        XCTAssertEqual(Budget(totalAmount: 0, spentAmount: 5_000).displaySpentRatio, 0)
    }
}
