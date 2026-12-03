//
//  ProductTitleParser.swift
//  CalculateMaster
//
//  📘 教學：從購物網站拷貝來的「商品名稱」裡，找出份量、單位、件數（還有價格，如果有的話）。
//
//  例如：
//    「可口可樂 600ml×24入」              → 600 ml，24 件
//    「舒潔 抽取式衛生紙 100抽x12包x6串」  → 100 個（抽），72 件
//    「桂格 燕麥片 1.1kg」                 → 1.1 kg，1 件
//    "Coca-Cola 12 fl oz, Pack of 12"      → 354.88 ml，12 件（英文單位換算成公制）
//
//  跟 PriceComparison 一樣只用 Foundation，不碰畫面，所以可以單獨測試。
//
//  📘 正規表示式（Regex）：Swift 5.7 以後可以寫 `/…/` 的 Regex 字面值，
//    比舊的 NSRegularExpression 好寫很多，而且寫錯編譯時就會報錯。
//

import Foundation

struct ParsedTitle: Equatable {
    var size: Double?
    var unit: MeasureUnit?
    var count: Int?
    var price: Double?

    /// 有沒有找到任何東西。
    var isEmpty: Bool {
        size == nil && count == nil && price == nil
    }
}

enum ProductTitleParser {
    static func parse(_ title: String) -> ParsedTitle {
        // 全形數字、符號（６００ｍｌ）先轉成半形，「×」「＊」「✕」統一成「x」。
        let text = (title.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? title)
            .replacingOccurrences(of: "×", with: "x")
            .replacingOccurrences(of: "✕", with: "x")
            .replacingOccurrences(of: "*", with: "x")

        var result = ParsedTitle()
        var sizeRange: Range<String.Index>?

        // 1. 重量、容量：數字 + 單位。長的單位要寫在前面（kg 在 g 前、ml 在 l 前），不然會先配到短的。
        //    (?![a-wyz]) 是「後面不能緊接著英文字母」，避免把「128GB」配成 128 g。
        //    但字母 x 要放行，因為「600mlx24」很常見（上面已經把 × 也換成 x 了）。
        //    英文的 fl oz、oz、lb 也收，再換算成 ml、g（App 裡只有公制單位）。
        let measure = /(?i)(\d+(?:\.\d+)?)\s*(kg|公斤|ml|毫升|cc|公升|fl\.?\s*oz|oz|lbs?|liters?|litres?|g|公克|克|l|升)(?![a-wyz])/
        if let match = text.firstMatch(of: measure), let number = Double(match.1) {
            let (unit, factor) = unit(for: String(match.2))
            // 英制換算出來會有零頭（16.9 fl oz = 499.79 ml），100 以上就四捨五入到整數。
            let converted = number * factor
            result.size = factor != 1 && converted >= 100
                ? converted.rounded()
                : (converted * 100).rounded() / 100
            result.unit = unit
            sizeRange = match.range
        } else {
            // 2. 沒有重量、容量時，找「100抽」「30顆」這種算個數的。
            let pieces = /(?i)(\d+(?:\.\d+)?)\s*(抽|片|張|顆|粒|錠|枚|個|pcs|pieces?|sheets?|ct\b|count|tablets?|capsules?)/
            if let match = text.firstMatch(of: pieces) {
                result.size = Double(match.1)
                result.unit = .piece
                sizeRange = match.range
            }
        }

        // 3. 件數：「x24」「24入」「x12包」都算。有好幾個就相乘（100抽x12包x6串 → 72）。
        //    英文：「pack of 12」「12-pack」「12 pk」「12 cans」。
        let multiplier = /(?i)(?:x|pack\s+of)\s*(\d+)\s*(?:入|包|瓶|罐|盒|袋|組|件|捲|支|條|串|箱|杯)?|(\d+)\s*-?\s*(?:入|包|瓶|罐|盒|袋|組|件|捲|支|條|串|箱|杯|pack\b|pk\b|bottles?|cans?|rolls?|bags?|boxes)/
        var count = 1
        var foundCount = false
        for match in text.matches(of: multiplier) {
            // 已經被當成份量的那段不要重複算。
            if let sizeRange, sizeRange.overlaps(match.range) { continue }
            if let number = Int(match.1 ?? match.2 ?? ""), number > 0 {
                count *= number
                foundCount = true
            }
        }
        if foundCount { result.count = count }

        // 4. 價格：「$299」「NT$1,299」「299元」。
        let priceRegex = /(?:NT\$|\$)\s*(\d[\d,]*(?:\.\d+)?)|(\d[\d,]*(?:\.\d+)?)\s*元/
        if let match = text.firstMatch(of: priceRegex),
           let digits = match.1 ?? match.2 {
            result.price = Double(digits.replacingOccurrences(of: ",", with: ""))
        }

        return result
    }

    /// 文字 → 單位，和「要乘多少才會變成這個單位」（英制換公制用）。
    private static func unit(for text: String) -> (MeasureUnit, Double) {
        let lower = text.lowercased()
        if lower.hasPrefix("fl") { return (.milliliter, 29.5735) }
        switch lower {
        case "kg", "公斤": return (.kilogram, 1)
        case "ml", "毫升", "cc": return (.milliliter, 1)
        case "l", "公升", "升", "liter", "liters", "litre", "litres": return (.liter, 1)
        case "oz": return (.gram, 28.3495)
        case "lb", "lbs": return (.gram, 453.592)
        default: return (.gram, 1)
        }
    }

    /// 商品名稱太長時截短，當作卡片上的名字（結果列表才不會擠成好幾行）。
    static func shortName(from title: String, maxLength: Int = 20) -> String {
        let trimmed = title
            .split(whereSeparator: \.isNewline).first.map(String.init)?
            .trimmingCharacters(in: .whitespaces) ?? ""
        return trimmed.count > maxLength ? String(trimmed.prefix(maxLength)) + "…" : trimmed
    }
}

/// 要填進一張商品卡片的資料。「貼上商品名稱」和「掃描」都產生這個，再交給 AverageView 填進去。
///
/// 📘 兩個功能共用同一個「填資料」的出口，填卡片的規則只寫一次。
struct ProductFill {
    var name: String?
    var size: Double?
    var unit: MeasureUnit?
    var count: Int?
    var price: Double?

    /// 從一行商品名稱產生：名稱截短，份量、件數、價格用 ProductTitleParser 拆出來。
    init(title: String) {
        let parsed = ProductTitleParser.parse(title)
        name = ProductTitleParser.shortName(from: title)
        size = parsed.size
        unit = parsed.unit
        count = parsed.count
        price = parsed.price
    }

    init() {}
}
