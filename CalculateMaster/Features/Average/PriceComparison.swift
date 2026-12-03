//
//  PriceComparison.swift
//  CalculateMaster
//
//  📘 教學：「算均價」的資料和計算，跟 TipCalculator.swift 一樣不 import SwiftUI。
//
//  舊版 AverageVC.swift 的公式：價格 ÷（件數 × 數量），一次只能算一個商品，
//  而且「100 克 30 元」和「1 公斤 250 元」要自己換算成同一個單位才能比。
//
//  新版：
//    - 每個商品記「價格、每件份量、單位、件數」。
//    - 自動換算成同一個基準（每 100 g、每 100 ml、每個），再標出最便宜的（順序維持輸入順序）。
//    - 重量和容量不能互相比，所以分開比較。
//

import Foundation

// MARK: - 單位

/// 📘 enum + CaseIterable：列出所有選項，畫面上的 Picker 直接用 `MeasureUnit.allCases` 產生選單，
///    就不用像舊版那樣自己準備一個 [String] 陣列給 UIPickerView。
enum MeasureUnit: String, CaseIterable, Identifiable {
    case gram = "g"
    case kilogram = "kg"
    case milliliter = "ml"
    case liter = "L"
    case piece = "個"

    var id: Self { self }

    /// 畫面上顯示的單位。g、kg、ml、L 各國通用，只有「個」要翻譯（英文是 pcs）。
    ///
    /// 📘 rawValue 是程式內部用的固定值，不要直接拿來顯示；要翻譯的字用 String(localized:)，
    ///    系統會依手機語言到 Localizable.xcstrings 找對應的翻譯。
    ///    UIKit 時代的寫法是 NSLocalizedString("個", comment: "")，意思一樣。
    var symbol: String {
        self == .piece ? String(localized: "個") : rawValue
    }

    var kind: MeasureKind {
        switch self {
        case .gram, .kilogram: .weight
        case .milliliter, .liter: .volume
        case .piece: .count
        }
    }

    /// 換算成基本單位（g、ml、個）要乘多少。
    var factorToBase: Double {
        switch self {
        case .kilogram, .liter: 1000
        case .gram, .milliliter, .piece: 1
        }
    }
}

/// 單位的種類：同一種才能互相比較。
enum MeasureKind: CaseIterable {
    case weight, volume, count

    /// 比價的基準量：重量、容量看「每 100」，個數看「每 1 個」。
    var basisAmount: Double {
        switch self {
        case .weight, .volume: 100
        case .count: 1
        }
    }

    var basisLabel: String {
        switch self {
        case .weight: String(localized: "每 100 g")
        case .volume: String(localized: "每 100 ml")
        case .count: String(localized: "每個")
        }
    }
}

// MARK: - 商品

struct Product: Identifiable {
    let id = UUID()
    var name = ""
    var priceText = ""
    /// 每件的份量，例如一瓶 500（ml）、一包 12（個）。
    var sizeText = ""
    var unit: MeasureUnit = .gram
    /// 幾件，例如一組 6 瓶。
    var count = 1

    /// 每個基準量的價格，例如「每 100 g 12.5 元」。資料不齊或是 0 時回傳 nil。
    ///
    /// 📘 回傳 Optional（Double?），讓畫面自己決定「還沒填完」要顯示什麼，
    ///    不會像舊版那樣除以 0 算出 inf 或 nan。
    var unitPrice: Double? {
        guard let price = NumberInput.parse(priceText),
              let size = NumberInput.parse(sizeText),
              price >= 0, size > 0, count > 0
        else { return nil }

        let totalInBase = size * unit.factorToBase * Double(count)
        return price / totalInBase * unit.kind.basisAmount
    }
}

// MARK: - 比較結果

struct ComparisonEntry: Identifiable {
    let id: UUID
    let displayName: String
    let kind: MeasureKind
    let unitPrice: Double
    /// 比同種類最便宜的貴幾 %；最便宜的是 0。
    let percentMoreThanCheapest: Double

    var isCheapest: Bool { percentMoreThanCheapest == 0 }
}

enum PriceComparison {
    /// 把所有填好的商品變成比較結果，**順序跟輸入的一樣**（商品 A、B、C…）。
    ///
    /// 📘 一開始是「由便宜排到貴」，但實際用起來，結果一直換位置，很容易對錯商品。
    ///    所以順序固定照輸入的，最便宜的改用皇冠、綠底標出來。
    ///    重量、容量、個數還是各自比（每一列只跟同種類的最便宜比）。
    static func entries(for products: [Product]) -> [ComparisonEntry] {
        // 📘 先算好名字（沒填就叫「商品 A、B、C…」），再過濾掉還沒填完的。
        let named = products.enumerated().compactMap { index, product -> (Product, String, Double)? in
            guard let price = product.unitPrice else { return nil }
            return (product, displayName(for: product, at: index), price)
        }

        // 📘 Dictionary(grouping:by:)：依種類分組，再算出每一組最便宜的單價。
        //    結果像 [.weight: 50, .volume: 12]。
        let cheapestByKind = Dictionary(grouping: named) { $0.0.unit.kind }
            .compactMapValues { group in group.map(\.2).min() }

        return named.compactMap { product, name, price in
            let kind = product.unit.kind
            guard let cheapest = cheapestByKind[kind] else { return nil }
            let percent = cheapest > 0 ? (price / cheapest - 1) * 100 : 0
            return ComparisonEntry(
                id: product.id,
                displayName: name,
                kind: kind,
                unitPrice: price,
                percentMoreThanCheapest: percent
            )
        }
    }

    static func displayName(for product: Product, at index: Int) -> String {
        let trimmed = product.name.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { return trimmed }
        // 0 → A、1 → B…
        let letter = Character(UnicodeScalar(UInt8(65 + index % 26)))
        return String(localized: "商品 \(String(letter))")
    }
}
