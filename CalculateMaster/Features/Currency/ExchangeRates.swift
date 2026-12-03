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

/// 一份匯率表：每 1 美元可以換多少該幣別（資料來源以美元為基準）。
///
/// 📘 Codable：可以直接轉成 JSON 存檔、再讀回來，離線快取就靠它。
///    Sendable：Swift 6 的並行檢查要求「在不同執行緒之間傳遞的資料」是安全的；
///    只有 let/var 基本型別的 struct 本來就安全，標上去讓編譯器幫忙檢查。
struct ExchangeRates: Codable, Sendable {
    var perUSD: [String: Double]
    /// App 上網查到這份匯率的時間（用來判斷要不要再查一次）。
    var fetchedAt: Date
    /// 資料來源更新這份匯率的時間（顯示在畫面上）。
    ///
    /// 📘 為什麼是 Optional（`Date?`）？手機裡可能存著舊版（RTER 時期）的快取，那份 JSON 沒有這個欄位。
    ///    Codable 遇到「非 Optional 但 JSON 裡沒有」的欄位會解碼失敗，整份快取就讀不出來；
    ///    設成 Optional，舊快取讀進來這欄就是 nil，照樣能用。改存檔格式時都要想到這件事。
    var sourceUpdatedAt: Date?

    /// 畫面上顯示的「資料時間」：有來源時間就用它，沒有就用查到的時間。
    var displayDate: Date {
        sourceUpdatedAt ?? fetchedAt
    }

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

    /// 第一次打開時「換成」哪個幣別：手機地區的幣別（台灣 → TWD、美國 → USD），不在清單裡就用美金。
    ///
    /// 📘 Locale.current.currency 是系統設定裡「地區」對應的幣別，跟語言無關。
    ///    @AppStorage 只有在還沒存過值時才用這個預設值，使用者選過就會記住他選的。
    static var defaultTo: String {
        let local = Locale.current.currency?.identifier ?? "USD"
        return all.contains { $0.code == local } ? local : "USD"
    }

    /// 第一次打開時「從」哪個幣別換：日圓（台灣人最常去），本地就是日圓的話改成美金。
    static var defaultFrom: String {
        defaultTo == "JPY" ? "USD" : "JPY"
    }

    /// 旅遊常用的幣別，台幣、美金、日圓放前面。
    static let all: [Currency] = [
        "TWD", "USD", "JPY", "KRW", "EUR", "GBP", "HKD", "MOP", "CNY",
        "SGD", "MYR", "THB", "VND", "PHP", "IDR", "AUD", "NZD", "CAD", "CHF",
    ].map { Currency(code: $0) }
}
