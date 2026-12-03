//
//  TipCalculator.swift
//  CalculateMaster
//
//  📘 教學：把「計算」和「畫面」分開。
//
//  舊版 tipVC.swift 把所有東西寫在 VC 裡：
//    - 10 個 @IBOutlet（price1…price5、qty1…qty5）
//    - 按下按鈕時從每個 textField 讀 .text、轉 Double、相加、再寫回 showTotal.text
//  畫面和計算黏在一起，想多加第 6 列就要回 storyboard 拖元件、拉 outlet、改公式。
//
//  新版：
//    - 這個檔案只有「資料」和「怎麼算」，完全不 import SwiftUI，也不知道畫面長怎樣。
//    - TipView.swift 只負責顯示和輸入。
//  好處：項目數量變成陣列，想要幾列就幾列；計算邏輯以後也可以單獨寫測試。
//

import Foundation

/// 一個消費項目：單價 × 數量。
///
/// 📘 `Identifiable`：每一列都有獨一無二的 id。
///    SwiftUI 的 `ForEach` 靠它分辨「哪一列是哪一列」，
///    刪除或新增時才知道要動哪一列，就像 UITableView 的 indexPath，但不會因為刪掉一列而錯位。
struct TipItem: Identifiable {
    let id = UUID()

    /// 📘 價格先存「使用者打的文字」，算的時候再轉成數字。
    ///    這樣打到一半（例如「12.」）也不會被系統改掉，跟舊版讀 textField.text 一樣的概念。
    var priceText = ""
    var quantity = 1

    var amount: Double {
        (NumberInput.parse(priceText) ?? 0) * Double(quantity)
    }
}

/// 小費的計算結果。
struct TipSummary {
    var subtotal: Double
    var tipPercent: Int
    var people: Int

    var tip: Double { subtotal * Double(tipPercent) / 100 }
    var total: Double { subtotal + tip }
    var perPerson: Double { total / Double(max(people, 1)) }

    init(items: [TipItem], tipPercent: Int, people: Int) {
        self.subtotal = items.reduce(0) { $0 + $1.amount }
        self.tipPercent = tipPercent
        self.people = people
    }
}
