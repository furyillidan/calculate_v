//
//  CalculateMasterApp.swift
//  CalculateMaster
//
//  📘 教學：這個檔案就是新版的「AppDelegate + Main.storyboard 的起點」。
//
//  舊版（UIKit）：
//    - AppDelegate.swift 有 @UIApplicationMain，App 從這裡開始。
//    - Info.plist 的 UIMainStoryboardFile = Main，系統去讀 Main.storyboard，
//      再找「Is Initial View Controller」那個箭頭指向的 Tab Bar Controller。
//
//  新版（SwiftUI）：
//    - @main 取代 @UIApplicationMain。
//    - 不需要 storyboard，也不需要 Info.plist 指定起始畫面：
//      `WindowGroup { ContentView() }` 就是「起始箭頭指向 ContentView」。
//    - Info.plist 也不用自己寫了：專案設定 GENERATE_INFOPLIST_FILE = YES，
//      Xcode 會從 Build Settings 的 INFOPLIST_KEY_… 自動產生（例如顯示名稱、只支援直向）。
//

import SwiftUI

@main
struct CalculateMasterApp: App {
    /// 使用者在「設定」選的外觀。
    @AppStorage("appearance") private var appearance: Appearance = .system

    var body: some Scene {
        WindowGroup {
            ContentView()
                // 📘 .preferredColorScheme 放在最外層，整個 App（含所有分頁）一起換。
                //    UIKit 要設 window.overrideUserInterfaceStyle = .dark。
                .preferredColorScheme(appearance.colorScheme)
                // 📘 App 一打開就開始處理「之前沒收尾的購買」，整個 App 執行期間都在聽。
                .task {
                    await TipJar.finishPendingTransactions()
                }
        }
    }
}
