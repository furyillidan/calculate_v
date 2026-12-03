//
//  CurrencyStore.swift
//  CalculateMaster
//
//  📘 教學：@Observable 的「資料管理員」。
//
//  前兩頁的資料都是 @State 的 struct，因為只是「畫面上打的字」。
//  匯率不一樣：要上網、要存檔、要記住「正在載入」或「失敗了」，
//  這些流程放在 View 裡會讓畫面程式變得很亂，所以獨立成一個 class。
//
//  對照 UIKit：
//    以前會寫在 VC 裡（getRter()、rterDataList），或另外寫一個 Manager + delegate / NotificationCenter
//    通知 VC「資料好了，請 reloadAllComponents」。
//    @Observable 讓 SwiftUI 自動知道哪些屬性變了，用到那個屬性的畫面就會重畫，不用自己通知。
//

import Foundation
import Observation

/// 📘 @MainActor：這個 class 的屬性只在主執行緒改，因為畫面會讀它。
///    等於 UIKit 時代「回到 DispatchQueue.main 再更新 UI」，但由編譯器（Swift 6）幫你檢查。
@MainActor
@Observable
final class CurrencyStore {
    enum Status {
        case idle
        case loading
        case failed
    }

    /// 目前的匯率：先用手機裡存的，抓到新的再換掉。
    private(set) var rates: ExchangeRates?
    private(set) var status: Status = .idle

    init() {
        // 📘 一打開就先拿快取來用，畫面馬上有東西可以算，不用等網路。
        rates = RateCache.load()
    }

    /// 正在用舊匯率（剛剛更新失敗，但手機裡有上次的資料）。
    var isOffline: Bool {
        status == .failed && rates != nil
    }

    /// 切到這一頁時呼叫：1 小時內查過就不再查，避免每次切分頁都上網。
    /// （資料來源一天才更新一次，免費版也有請求次數限制，查太勤沒有意義。）
    func refreshIfNeeded() async {
        if let rates, Date.now.timeIntervalSince(rates.fetchedAt) < 60 * 60 {
            return
        }
        await refresh()
    }

    /// 往下拉重新整理、或按「再試一次」時呼叫。
    func refresh() async {
        status = .loading
        do {
            let latest = try await RateService.fetchLatest()
            rates = latest
            RateCache.save(latest)
            status = .idle
        } catch {
            status = .failed
        }
    }
}
