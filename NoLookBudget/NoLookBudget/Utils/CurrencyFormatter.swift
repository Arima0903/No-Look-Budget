import Foundation

// NumberFormatterは生成コストが高いためキャッシュする
private let _currencyFormatter: NumberFormatter = {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.groupingSeparator = ","
    return f
}()

/// 金額を3桁カンマ区切りでフォーマットする（Int版）
/// - Parameter value: フォーマットする金額
/// - Returns: カンマ区切りの文字列（例: 1,500）
func formatCurrency(_ value: Int) -> String {
    return _currencyFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
}

/// 金額を3桁カンマ区切りでフォーマットする（Double版）
/// - Parameter value: フォーマットする金額（小数点以下は切り捨て）
/// - Returns: カンマ区切りの文字列（例: 1,500）
func formatCurrency(_ value: Double) -> String {
    formatCurrency(Int(value))
}
