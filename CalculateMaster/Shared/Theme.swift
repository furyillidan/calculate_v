//
//  Theme.swift
//  CalculateMaster
//
//  📘 教學：App 的配色。
//
//  顏色放在 Assets.xcassets 裡：
//    - AccentColor：主色（亮橘），按鈕、Tab Bar、選單、結果數字都會自動用它（.tint）。
//      舊版是每個按鈕自己設 backgroundColor / borderColor，要改色就要一個一個改。
//    - AppBackground：頁面底色（淺色模式是奶油色，深色模式是深咖啡色）。
//  每個顏色在 Assets 裡都有「淺色、深色」兩個版本，系統會自動切換。
//
//  專案有開 ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS，
//  所以 Assets 裡的顏色可以直接寫 `Color.appBackground`，打錯字編譯就會報錯，
//  不像 UIKit 的 UIColor(named: "AppBackground") 打錯只會在執行時拿到 nil。
//

import SwiftUI

extension View {
    /// 換掉 Form / List 預設的灰色底，改成 App 的奶油色底。
    ///
    /// 📘 自訂的 modifier：把常用的幾個修飾包成一個，三個分頁都用 `.appBackground()`，
    ///    以後想換底色只要改這裡。就像 UIKit 寫一個 BaseViewController 讓每頁繼承，但不用繼承。
    func appBackground() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(Color.appBackground)
    }
}

/// 外觀設定：跟隨系統／淺色／深色。
///
/// 📘 enum 加上 `String` 原始值，@AppStorage 就能直接存它（存進去的是 "system"、"light"、"dark"）。
///    CaseIterable 讓我們用 allCases 列出所有選項，Identifiable 讓 ForEach 認得每一個。
enum Appearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: Self { self }

    var title: String {
        switch self {
        // 📘 回傳 String 的地方要自己寫 String(localized:)。
        //    Text("淺色") 這種直接寫在畫面上的字，SwiftUI 會自動當成要翻譯的 key；
        //    但先存成 String 再丟給 Text(變數)，SwiftUI 就當它是「已經翻好的字」，不會再翻。
        case .system: String(localized: "跟隨系統")
        case .light: String(localized: "淺色")
        case .dark: String(localized: "深色")
        }
    }

    /// 給 .preferredColorScheme 用：nil 代表「不指定，跟系統一樣」。
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
