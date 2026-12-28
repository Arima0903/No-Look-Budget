import Foundation
import SwiftData

/// ウィジェットへのデータ橋渡し管理クラス
///
/// SwiftData はクロスプロセス（メインアプリ ↔ Widget Extension）の
/// データ可視性を保証しないため、UserDefaults (App Group) を経由してデータを共有する。
/// - メインアプリ側: save() でデータを書き込む
/// - ウィジェット側: UserDefaults を直接読み込む
///
/// App Group ID: group.com.arima0903.NoLookBudget

// MARK: - 共有データ構造（Codable）

struct WidgetBudgetSnapshot: Codable {
    let budgetTotal: Double   // 手取り総額（incomeAmount ?? totalAmount）
    let budgetSpent: Double   // 使用済み（固定費込み）
    let categories: [WidgetCategorySnapshot]
    let usePercentageDisplay: Bool  // パーセント表示モード（プレミアム機能）
}

struct WidgetCategorySnapshot: Codable {
    let name: String
    let remainingAmount: Int  // 残り予算（マイナスあり）
    let ratio: Double         // 使用率（0〜1）
}

// MARK: - 書き込みロジック（メインアプリ専用）

@MainActor
enum WidgetDataManager {
    private static let suiteName = "group.com.arima0903.NoLookBudget"
    private static let key = "widget_budget_snapshot_v1"

    /// TransactionService / ConfigurationViewModel の save 後に呼ぶ
    static func save(context: ModelContext) {
        guard let defaults = UserDefaults(suiteName: suiteName) else { return }
        if let encoded = try? JSONEncoder().encode(makeSnapshot(context: context)) {
            defaults.set(encoded, forKey: key)
        }
    }

    /// 当月の予算とカテゴリ別支出からスナップショットを組み立てる
    static func makeSnapshot(context: ModelContext) -> WidgetBudgetSnapshot {
        // 当月予算を取得
        let budgetDesc = FetchDescriptor<Budget>(sortBy: [SortDescriptor(\.month, order: .reverse)])
        let budgets = (try? context.fetch(budgetDesc)) ?? []
        let calendar = Calendar.current
        let currentYM = calendar.dateComponents([.year, .month], from: Date())
        let budget = budgets.first(where: {
            let c = calendar.dateComponents([.year, .month], from: $0.month)
            return c.year == currentYM.year && c.month == currentYM.month
        }) ?? budgets.first

        let displayTotal = budget?.incomeAmount ?? budget?.totalAmount ?? 0.0
        let fixedAndSavings = displayTotal - (budget?.totalAmount ?? 0.0)
        let budgetSpent = (budget?.spentAmount ?? 0.0) + fixedAndSavings

        // カテゴリ取得（その他を除外、プレミアム: 9個、無償: 6個）
        let catDesc = FetchDescriptor<ItemCategory>(sortBy: [SortDescriptor(\.orderIndex)])
        let cats = (try? context.fetch(catDesc)) ?? []
        let monthlyCatSpent = monthlyCategorySpent(context: context)
        let isPremium = UserDefaults.standard.bool(forKey: "isPremiumEnabled")
        let maxCats = isPremium ? 9 : 6
        let displayCats = cats.filter { $0.name != "その他" }
        let catSnapshots = displayCats.prefix(maxCats).map { cat in
            let spent = monthlyCatSpent[cat.id] ?? 0
            return WidgetCategorySnapshot(
                name: cat.name,
                remainingAmount: Int(cat.totalAmount - spent),
                ratio: cat.totalAmount > 0 ? (spent / cat.totalAmount) : 0.0
            )
        }

        let usePercentage = UserDefaults.standard.bool(forKey: "widgetPercentageDisplay")
        return WidgetBudgetSnapshot(
            budgetTotal: displayTotal,
            budgetSpent: budgetSpent,
            categories: Array(catSnapshots),
            usePercentageDisplay: usePercentage
        )
    }

    /// 当月のカテゴリ別支出額を集計する（収入・立替・固定費は除外）
    /// - Note: ItemCategory.spentAmount は月をまたいで累積するため使用しない
    private static func monthlyCategorySpent(context: ModelContext) -> [UUID: Double] {
        let calendar = Calendar.current
        let currentYM = calendar.dateComponents([.year, .month], from: Date())
        guard let startOfMonth = calendar.date(from: currentYM),
              let endOfMonth = calendar.date(
                byAdding: DateComponents(month: 1, day: -1, hour: 23, minute: 59, second: 59),
                to: startOfMonth
              )
        else { return [:] }

        let descriptor = FetchDescriptor<ExpenseTransaction>(predicate: #Predicate { tx in
            tx.date >= startOfMonth && tx.date <= endOfMonth
            && tx.isIncome == false && tx.isIOU == false && tx.isFixedCost == false
        })
        var result: [UUID: Double] = [:]
        for tx in (try? context.fetch(descriptor)) ?? [] {
            if let catId = tx.categoryId {
                result[catId, default: 0] += tx.amount
            }
        }
        return result
    }

    /// ウィジェット側から呼ぶ読み込みメソッド（Widgetターゲットからも参照可）
    static func load() -> WidgetBudgetSnapshot? {
        guard
            let defaults = UserDefaults(suiteName: suiteName),
            let data = defaults.data(forKey: key),
            let snapshot = try? JSONDecoder().decode(WidgetBudgetSnapshot.self, from: data)
        else { return nil }
        return snapshot
    }
}
