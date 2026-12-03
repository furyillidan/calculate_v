//
//  ExchangeRates.swift
//  CalculateMaster
//
//  📘 教學：匯率的「資料」和「換算」，對應舊版 calculate/RterModel.swift。
//
//  舊版 RterModel 為每個幣別各寫一個屬性（USDEUR、USDTWD、USDJPY…共 19 個），
//  想加一個幣別就要改 struct；API 少回一個，`(result?.USDEUR)!` 就閃退。
//  新版用字典 [幣別代碼: 匯率]，API 回什麼就收什麼，要顯示哪些幣別另外列在 Currency.all。
//

import Foundation

/// 一份匯率表：每 1 美元可以換多少該幣別（RTER 的資料以美元為基準）。
///
/// 📘 Codable：可以直接轉成 JSON 存檔、再讀回來，離線快取就靠它。
///    Sendable：Swift 6 的並行檢查要求「在不同執行緒之間傳遞的資料」是安全的；
///    只有 let/var 基本型別的 struct 本來就安全，標上去讓編譯器幫忙檢查。
struct ExchangeRates: Codable, Sendable {
    var perUSD: [String: Double]
    /// App 查到這份匯率的時間（顯示「更新於…」用）。
    var fetchedAt: Date

    func rate(for code: String) -> Double? {
        code == "USD" ? 1 : perUSD[code]
    }

    /// 換算：先換成美元，再換成目標幣別。
    /// 舊版 transferVC 的公式一樣是 `(輸入 / coin1) * coin2`，
    /// 只是這裡查不到就回傳 nil，不會用預設的 1.0 算出錯的結果。
    func convert(_ amount: Double, from: String, to: String) -> Double? {
        guard let fromRate = rate(for: from), let toRate = rate(for: to), fromRate > 0 else {
            return nil
        }
        return amount / fromRate * toRate
    }
}

/// 畫面上可以選的幣別。
struct Currency: Identifiable, Hashable {
    let code: String
    var id: String { code }

    /// 📘 幣別名稱交給系統翻譯：中文環境顯示「日圓」，英文環境顯示「Japanese Yen」，
    ///    不用像舊版自己寫死 "日幣(JPY)"。
    var name: String {
        Locale.current.localizedString(forCurrencyCode: code) ?? code
    }

    /// 旅遊常用的幣別，台幣、美金、日圓放前面。
    static let all: [Currency] = [
        "TWD", "USD", "JPY", "KRW", "EUR", "GBP", "HKD", "MOP", "CNY",
        "SGD", "MYR", "THB", "VND", "PHP", "IDR", "AUD", "NZD", "CAD", "CHF",
    ].map { Currency(code: $0) }
}
