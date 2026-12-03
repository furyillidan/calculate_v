//
//  RateService.swift
//  CalculateMaster
//
//  📘 教學：上網抓匯率 + 存在手機裡，對應舊版 support/NetService.swift。
//
//  舊版：
//    - 資料來源 RTER.info。
//    - CocoaPods 裝 Alamofire，NetService 包一層 SessionManager。
//    - 用 callback（閉包）回傳結果：NetService.shared.getRterData { response in … }
//    - 沒有快取：沒網路就跳「網路連線有問題」，什麼都不能算。
//
//  新版：
//    - 資料來源改成 ExchangeRate-API（條款清楚，見下方 endpoint 的說明）。
//    - 系統內建的 URLSession 就夠了，不需要任何第三方套件。
//    - async/await：程式碼由上往下讀，就是執行的順序，不用一層包一層的 callback。
//    - 每次抓到就存一份 JSON 到手機，下次沒網路時拿出來用。
//

import Foundation

enum RateService {
    /// 資料來源：ExchangeRate-API 的免費版（不用註冊、不用 API Key，以美元為基準，一天更新一次）。
    ///
    /// 📘 為什麼不用舊版的 RTER.info？它沒有公開的使用條款，不確定能不能用在上架的 App。
    ///    ExchangeRate-API 的文件寫明可以用在 App 裡（含商業用途），條件是畫面上要標示來源
    ///    「Rates By Exchange Rate API」並連到它的網站 → 標示寫在 CurrencyView 的頁尾。
    ///    文件：https://www.exchangerate-api.com/docs/free
    static let endpoint = URL(string: "https://open.er-api.com/v6/latest/USD")!

    /// 標示來源用的網址。
    static let attributionURL = URL(string: "https://www.exchangerate-api.com")!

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

    /// 把 ExchangeRate-API 的 JSON 轉成 ExchangeRates。
    ///
    /// 回傳的格式長這樣（只列出用得到的欄位）：
    ///   { "result": "success",
    ///     "time_last_update_unix": 1796256151,
    ///     "base_code": "USD",
    ///     "rates": { "USD": 1, "TWD": 32.96, "JPY": 160.6, … } }
    ///
    /// 📘 換來源只改了這個函式：它的格式剛好也是「1 美元換多少」，
    ///    所以 ExchangeRates、換算公式、畫面全都不用動。這就是把「抓資料」和「用資料」分開寫的好處。
    static func parse(_ data: Data, fetchedAt: Date) throws -> ExchangeRates {
        // 📘 只在這個函式裡用到的型別，可以直接寫在函式裡面。
        //    CodingKeys 把 JSON 的蛇形命名（time_last_update_unix）對應到 Swift 習慣的駝峰命名。
        struct Response: Decodable {
            let result: String
            let baseCode: String
            let lastUpdate: TimeInterval
            let rates: [String: Double]

            enum CodingKeys: String, CodingKey {
                case result, rates
                case baseCode = "base_code"
                case lastUpdate = "time_last_update_unix"
            }
        }

        let response = try JSONDecoder().decode(Response.self, from: data)
        guard response.result == "success", response.baseCode == "USD" else {
            throw URLError(.cannotParseResponse)
        }

        var perUSD = response.rates.filter { $0.value > 0 }
        perUSD["USD"] = 1
        guard perUSD.count > 1 else { throw URLError(.cannotParseResponse) }

        return ExchangeRates(
            perUSD: perUSD,
            fetchedAt: fetchedAt,
            sourceUpdatedAt: Date(timeIntervalSince1970: response.lastUpdate)
        )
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
