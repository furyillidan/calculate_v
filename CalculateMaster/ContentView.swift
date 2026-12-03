//
//  ContentView.swift
//  CalculateMaster
//
//  📘 教學：這個檔案對應舊版 Main.storyboard 裡的「Tab Bar Controller」那個場景。
//
//  舊版做法：
//    1. 在 storyboard 拖一個 Tab Bar Controller。
//    2. 從它拉 "relationship segue → view controllers" 到 AverageVC、tipVC、transferVC、HelpVC。
//    3. 在每個 VC 的 Tab Bar Item 設 title（算均價…）和 image。
//
//  新版做法：全部用程式碼「描述」出來：
//    - `TabView { … }` ＝ Tab Bar Controller。
//    - 大括號裡每個 View ＝ 一條 relationship segue 連到的一個分頁。
//    - `.tabItem { Label("算均價", systemImage: …) }` ＝ 那個分頁的 Tab Bar Item（標題 + 圖示）。
//      systemImage 用的是 SF Symbols（Apple 內建圖示），不用再放 calculator.png、tips.png 進 Assets。
//
//  「使用說明」分頁這一版拿掉了：說明改成直接寫在各畫面上，使用者不用切分頁去讀。
//
//  📘 為什麼不用 iOS 18 的 `Tab("…") { }` 新寫法？
//    最低支援版本是 iOS 17，`Tab` 要 iOS 18 才有；`.tabItem` 兩邊都能用。
//

import SwiftUI

struct ContentView: View {
    /// 目前在哪個分頁。📘 TabView(selection:) ≈ tabBarController.selectedIndex，每個分頁用 .tag 標號碼。
    @State private var selectedTab = ScreenshotDemo.tab

    var body: some View {
        TabView(selection: $selectedTab) {
            AverageView()
                .tabItem {
                    Label("算均價", systemImage: "scalemass")
                }
                .tag(0)

            TipView()
                .tabItem {
                    Label("算小費", systemImage: "fork.knife")
                }
                .tag(1)

            CurrencyView()
                .tabItem {
                    Label("算匯率", systemImage: "dollarsign.arrow.circlepath")
                }
                .tag(2)

            // 📘 第四個分頁：外觀設定、自願打賞（取代舊版的廣告 bar）、關於。
            SettingsView()
                .tabItem {
                    Label("設定", systemImage: "gearshape")
                }
                .tag(3)
        }
    }
}

// 📘 教學：#Preview 就是「storyboard 的畫布」。
//   打開這個檔案後按 ⌥⌘↩（Editor ▸ Canvas）就會在右邊看到畫面，
//   改程式碼、存檔，畫面會跟著更新，不用每次都跑模擬器。
#Preview {
    ContentView()
}
