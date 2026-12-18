import Foundation

enum CurrencyFormatter {
    static func formatWholeCurrency(_ amount: Double, symbol: String) -> String {
        let safeAmount = amount.isFinite ? amount : 0
        let isNegative = safeAmount < 0
        let absAmount = abs(safeAmount)

        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US")
        formatter.usesGroupingSeparator = true
        formatter.maximumFractionDigits = 0
        formatter.minimumFractionDigits = 0

        let rounded = absAmount.rounded()
        let numberString = formatter.string(from: NSNumber(value: rounded)) ?? "\(Int(rounded))"
        return isNegative ? "-\(symbol)\(numberString)" : "\(symbol)\(numberString)"
    }

    static func formatCompactCurrency(_ amount: Double, symbol: String) -> String {
        let safeAmount = amount.isFinite ? amount : 0
        let isNegative = safeAmount < 0
        let absAmount = abs(safeAmount)
        let prefix = isNegative ? "-\(symbol)" : symbol

        if absAmount >= 1_000_000 {
            return String(format: "%@%.1fM", prefix, absAmount / 1_000_000)
        }
        if absAmount >= 100_000 {
            return String(format: "%@%.1fk", prefix, absAmount / 1_000)
        }
        return formatWholeCurrency(safeAmount, symbol: symbol)
    }

    static func formatCount(_ count: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US")
        formatter.usesGroupingSeparator = true
        return formatter.string(from: NSNumber(value: count)) ?? "\(count)"
    }

    static func formatDeltaPercent(_ percent: Double) -> String {
        let safe = percent.isFinite ? percent : 0
        let absVal = abs(safe)
        let formatted: String
        if absVal < 0.05 {
            return "0%"
        } else if absVal < 1.0 {
            formatted = String(format: "%.1f%%", absVal)
        } else {
            formatted = "\(Int(absVal.rounded()))%"
        }
        return safe >= 0 ? "▲ \(formatted)" : "▼ \(formatted)"
    }

    static func relativeAge(from date: Date, to now: Date) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(date)))
        if seconds < 60 {
            return "just now"
        }
        let minutes = seconds / 60
        if minutes < 60 {
            return "\(minutes)m ago"
        }
        let hours = minutes / 60
        if hours < 24 {
            return "\(hours)h ago"
        }
        let days = hours / 24
        return "\(days)d ago"
    }
}
