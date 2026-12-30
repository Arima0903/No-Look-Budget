import Foundation
import SwiftData

@Model
final class Budget {
    var id: UUID = UUID()
    var month: Date
    var totalAmount: Double
    var spentAmount: Double
    var hasSetDebtRecovery: Bool = false
    
    // 追加プロパティ
    var incomeAmount: Double?
    var savingsAmount: Double?
    
    init(month: Date = Date(), totalAmount: Double = 0, spentAmount: Double = 0, hasSetDebtRecovery: Bool = false, incomeAmount: Double? = nil, savingsAmount: Double? = nil) {
        self.month = month
        self.totalAmount = totalAmount
        self.spentAmount = spentAmount
        self.hasSetDebtRecovery = hasSetDebtRecovery
        self.incomeAmount = incomeAmount
        self.savingsAmount = savingsAmount
    }
    
    @Transient
    var remainingAmount: Double {
        return totalAmount - spentAmount
    }
}

// MARK: - 表示用の集計値（ホーム画面とウィジェットで共用）

extension Budget {
    /// 手取り総額（未設定の場合は予算総額）
    var displayTotal: Double { incomeAmount ?? totalAmount }

    /// 手取り総額のうち、固定費と先取り貯金に充てた額
    var fixedAndSavings: Double { displayTotal - totalAmount }

    /// 固定費・貯金込みの使用済み額
    var displaySpent: Double { spentAmount + fixedAndSavings }

    /// 手取り総額に対する使用率（予算超過時は1を超える）
    var displaySpentRatio: Double {
        displayTotal > 0 ? (displaySpent / displayTotal) : 0
    }
}

@Model
final class FixedCostSetting {
    var id: UUID = UUID()
    var name: String
    var amount: Double
    var orderIndex: Int
    
    init(name: String, amount: Double, orderIndex: Int) {
        self.name = name
        self.amount = amount
        self.orderIndex = orderIndex
    }
}
