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
//    - 自動換算成同一個基準（每 100 g、每 100 ml、每個），再比出最便宜的。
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
        case .weight: "每 100 g"
        case .volume: "每 100 ml"
        case .count: "每個"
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
    /// 把所有填好的商品排成比較結果：同種類放在一起，各自由便宜排到貴。
    static func entries(for products: [Product]) -> [ComparisonEntry] {
        // 📘 先算好名字（沒填就叫「商品 A、B、C…」），再過濾掉還沒填完的。
        let named = products.enumerated().compactMap { index, product -> (Product, String, Double)? in
            guard let price = product.unitPrice else { return nil }
            return (product, displayName(for: product, at: index), price)
        }

        return MeasureKind.allCases.flatMap { kind -> [ComparisonEntry] in
            let group = named.filter { $0.0.unit.kind == kind }
            guard let cheapest = group.map(\.2).min() else { return [] }

            return group
                .sorted { $0.2 < $1.2 }
                .map { product, name, price in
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
    }

    static func displayName(for product: Product, at index: Int) -> String {
        let trimmed = product.name.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { return trimmed }
        // 0 → A、1 → B…
        let letter = Character(UnicodeScalar(UInt8(65 + index % 26)))
        return "商品 \(letter)"
    }
}
