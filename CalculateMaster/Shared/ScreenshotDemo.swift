//
//  ScreenshotDemo.swift
//  CalculateMaster
//
//  📘 教學：拍 App Store 截圖用的「示範資料」。
//
//  送審要每個畫面各一張截圖，每次都手動打一堆數字很麻煩，也很難每次都一樣。
//  所以在啟動參數（launch arguments）加上 -screenshotDemo，畫面一打開就填好示範資料。
//
//  只在 Debug 版有效：Release（送審、上架）版的 arguments 永遠是空的，使用者不會看到。
//  #if DEBUG ＝ 編譯條件，跟 Objective-C 時代的 #ifdef DEBUG 一樣。
//
//  用法（終端機）：
//    xcrun simctl launch <模擬器> com.inow.calculate -screenshotDemo -screenshotTab 1
//  也可以在 Xcode 的 Edit Scheme ▸ Run ▸ Arguments 加上這些參數。
//
//  另外，@AppStorage 的值也能用啟動參數蓋掉（UserDefaults 會讀參數），例如：
//    -appearance dark                    → 深色模式
//    -currency.cardFeeEnabled YES        → 打開刷卡手續費
//

import Foundation

enum ScreenshotDemo {
    #if DEBUG
    private static let arguments = ProcessInfo.processInfo.arguments
    #else
    private static let arguments: [String] = []
    #endif

    static var isOn: Bool { arguments.contains("-screenshotDemo") }

    /// 一打開要停在哪個分頁（0 算均價、1 算小費、2 算匯率、3 設定）。
    static var tab: Int {
        guard let index = arguments.firstIndex(of: "-screenshotTab"),
              arguments.indices.contains(index + 1),
              let tab = Int(arguments[index + 1])
        else { return 0 }
        return tab
    }

    /// 一打開就顯示「掃描結果」畫面。
    static var showsScan: Bool { isOn && arguments.contains("-screenshotScan") }

    // MARK: - 示範資料

    /// 拍英文截圖時（啟動參數加 -AppleLanguages "(en)"）換成英文示範資料。
    private static var isEnglish: Bool {
        Locale.current.language.languageCode == .english
    }

    static var products: [Product]? {
        guard isOn else { return nil }
        if isEnglish {
            return [
                product("Water 16.9 fl oz × 24", price: "5.99", size: "500", unit: .milliliter, count: 24),
                product("Water 1.5 L × 12", price: "7.49", size: "1.5", unit: .liter, count: 12),
                product("Water 1 gal × 6", price: "9.99", size: "3.78", unit: .liter, count: 6),
            ]
        }
        return [
            product("600ml×24入", price: "459", size: "600", unit: .milliliter, count: 24),
            product("1.25L×12入", price: "399", size: "1.25", unit: .liter, count: 12),
            product("330ml×24罐", price: "379", size: "330", unit: .milliliter, count: 24),
        ]
    }

    static var tipItems: [TipItem]? {
        guard isOn else { return nil }
        if isEnglish {
            return [tipItem("64", quantity: 1), tipItem("18.5", quantity: 3)]
        }
        return [
            tipItem("1280", quantity: 1),
            tipItem("380", quantity: 3),
        ]
    }

    static var currencyAmount: String? {
        isOn ? "12800" : nil
    }

    /// 「掃描結果」畫面用的文字（假裝從網購截圖讀出來的）。
    static var scanLines: [String] {
        isEnglish ? [
            "Purified Drinking Water, 16.9 fl oz, Pack of 24",
            "★ 4.8 | 12,345 ratings",
            "$5.99",
            "List: $7.49",
            "FREE delivery Tomorrow",
            "Add to Cart",
        ] : scanLinesChinese
    }

    private static let scanLinesChinese = [
        "可口可樂 原味 寶特瓶 600ml×24入",
        "★ 4.9 | 已售出 2,345",
        "$459",
        "$529",
        "免運 | 24小時到貨",
        "加入購物車",
    ]

    private static func product(_ name: String, price: String, size: String, unit: MeasureUnit, count: Int) -> Product {
        var product = Product()
        product.name = name
        product.priceText = price
        product.sizeText = size
        product.unit = unit
        product.count = count
        return product
    }

    private static func tipItem(_ price: String, quantity: Int) -> TipItem {
        var item = TipItem()
        item.priceText = price
        item.quantity = quantity
        return item
    }
}
