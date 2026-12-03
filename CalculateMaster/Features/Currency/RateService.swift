//
//  RateService.swift
//  CalculateMaster
//
//  📘 教學：上網抓匯率 + 存在手機裡，對應舊版 support/NetService.swift。
//
//  舊版：
//    - CocoaPods 裝 Alamofire，NetService 包一層 SessionManager。
//    - 用 callback（閉包）回傳結果：NetService.shared.getRterData { response in … }
//    - 沒有快取：沒網路就跳「網路連線有問題」，什麼都不能算。
//
//  新版：
//    - 系統內建的 URLSession 就夠了，不需要任何第三方套件。
//    - async/await：程式碼由上往下讀，就是執行的順序，不用一層包一層的 callback。
//    - 每次抓到就存一份 JSON 到手機，下次沒網路時拿出來用。
//

import Foundation

enum RateService {
    /// 跟舊版同一個資料來源：RTER.info 的即時匯率（以美元為基準）。
    static let endpoint = URL(string: "https://tw.rter.info/capi.php")!

    /// 📘 `async throws`：這個函式要等網路（async），而且可能失敗（throws）。
    ///    呼叫的地方寫 `try await RateService.fetchLatest()`，
    ///    成功就拿到結果、失敗就跳到 catch，取代舊版 callback 裡的 switch response.result。
    static func fetchLatest() async throws -> ExchangeRates {
        var request = URLRequest(url: endpoint)
        request.timeoutInterval = 10   // 舊版 AFManager 也設 10 秒

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try parse(data, fetchedAt: .now)
    }

    /// 把 RTER 的 JSON 轉成 ExchangeRates。
    ///
    /// RTER 回傳的格式長這樣：
    ///   { "USDTWD": { "Exrate": 31.5, "UTC": "2026-12-03 06:00:03" }, "USDJPY": { … }, … }
    static func parse(_ data: Data, fetchedAt: Date) throws -> ExchangeRates {
        // 📘 只在這個函式裡用到的型別，可以直接寫在函式裡面。
        //    CodingKeys 把 JSON 的 "Exrate" 對應到 Swift 習慣的小寫 `rate`，
        //    舊版 RterData 為了對上 JSON 只好把屬性取名叫 `Exrate`、`UTC`。
        struct Entry: Decodable {
            let rate: Double?
            enum CodingKeys: String, CodingKey { case rate = "Exrate" }
        }

        let raw = try JSONDecoder().decode([String: Entry].self, from: data)

        var perUSD: [String: Double] = ["USD": 1]
        for (key, entry) in raw where key.hasPrefix("USD") && key.count == 6 {
            if let rate = entry.rate, rate > 0 {
                perUSD[String(key.dropFirst(3))] = rate   // "USDTWD" → "TWD"
            }
        }

        guard perUSD.count > 1 else { throw URLError(.cannotParseResponse) }
        return ExchangeRates(perUSD: perUSD, fetchedAt: fetchedAt)
    }
}

/// 把最後一次查到的匯率存在手機裡（離線時用）。
///
/// 📘 存在 Application Support 資料夾：使用者看不到、系統也不會自己清掉
///    （Caches 資料夾在手機空間不夠時可能被系統清空）。
///    資料很小（一個 JSON 檔），不需要 Core Data 或 SwiftData。
enum RateCache {
    private static var fileURL: URL {
        URL.applicationSupportDirectory.appending(path: "exchange-rates.json")
    }

    static func load() -> ExchangeRates? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(ExchangeRates.self, from: data)
    }

    static func save(_ rates: ExchangeRates) {
        do {
            try FileManager.default.createDirectory(
                at: .applicationSupportDirectory, withIntermediateDirectories: true
            )
            let data = try JSONEncoder().encode(rates)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            // 存不了快取不影響這次使用，只是下次離線時沒有資料可用。
            print("匯率快取存檔失敗：\(error)")
        }
    }
}
