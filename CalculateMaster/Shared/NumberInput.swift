//
//  NumberInput.swift
//  CalculateMaster
//
//  📘 教學：三個分頁都會用到的小工具，放在 Shared 資料夾。
//    原本寫在 TipCalculator.swift，等到第二、第三個地方也要用時才搬出來，
//    這樣不會一開始就為了「可能會共用」而過度設計。
//    專案用資料夾同步，所以在 Finder 搬檔案、建資料夾，Xcode 都會自動跟上。
//

import Foundation

/// 把使用者打的文字轉成數字。
enum NumberInput {
    /// 📘 有些地區的數字鍵盤小數點是「,」，所以先換成「.」再轉。
    ///    轉不出來（空白、亂打）就回傳 nil，不會像舊版 `Double(text)!` 那樣閃退。
    static func parse(_ text: String) -> Double? {
        let cleaned = text
            .trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: ",", with: ".")
        return Double(cleaned)
    }
}

extension Double {
    /// 顯示用：最多兩位小數，有千分位。例如 1234.5 → 「1,234.5」。
    ///
    /// 📘 舊版用 `String(total)`，會出現 123.45000000001 這種數字；
    ///    `formatted(...)` 是系統的數字格式，會依使用者的地區設定顯示。
    var displayString: String {
        formatted(.number.precision(.fractionLength(0...2)))
    }

    /// 填回輸入框用：不加千分位，小數點固定是「.」。例如 2000 → 「2000」。
    ///
    /// 📘 為什麼不能直接用 displayString？它會變成「2,000」，
    ///    而 NumberInput.parse 會把「,」當成小數點（有些地區這樣寫），讀回來就變成 2。
    ///    「給人看的格式」和「要再讀回來的格式」要分開。
    var inputString: String {
        formatted(
            .number
                .precision(.fractionLength(0...2))
                .grouping(.never)
                .locale(Locale(identifier: "en_US_POSIX"))
        )
    }
}
