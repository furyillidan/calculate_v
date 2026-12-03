//
//  TipView.swift
//  CalculateMaster
//
//  📘 教學：對應舊版 calculate/tipVC.swift（storyboard 的「算小費」場景）。
//
//  舊版 → 新版對照：
//    10 個 @IBOutlet UITextField    → `items` 陣列 + ForEach，要幾列就幾列
//    tipPercentage 文字框            → 分段按鈕（常用 %）+ Stepper 微調
//    calBtn + @IBAction calBtnPress → 不需要按鈕！數字一改，結果自動重算
//    showTotal.text = …             → 畫面直接讀 `summary`，不用手動改 label
//    touchesBegan → endEditing      → 右上角「完成」按鈕 + 往下滑收鍵盤
//

import SwiftUI

struct TipView: View {
    // 📘 @State：這個畫面自己的資料。
    //    UIKit 要「改資料 → 再手動去改 label.text」；
    //    SwiftUI 只要改 @State，用到它的畫面就會自動重畫。這就是不需要「計算」按鈕的原因。
    @State private var items: [TipItem] = ScreenshotDemo.tipItems ?? [TipItem()]
    @State private var tipPercent = ScreenshotDemo.isOn ? 15 : 10
    @State private var people = ScreenshotDemo.isOn ? 4 : 1

    // 📘 @FocusState：哪個輸入框正在打字，等於 UIKit 的 becomeFirstResponder / resignFirstResponder。
    //    設成 false 就會收起鍵盤（取代舊版的 self.view.endEditing(true)）。
    @FocusState private var isTyping: Bool

    private let tipPresets = [0, 5, 10, 15, 20]

    /// 📘 計算屬性：每次畫面重畫時都會重新算，永遠跟輸入同步。
    private var summary: TipSummary {
        TipSummary(items: items, tipPercent: tipPercent, people: people)
    }

    var body: some View {
        NavigationStack {
            // 📘 Form ≈ Static Cells 的 grouped UITableView：
            //    每個 Section 是一組圓角卡片，系統幫你處理間距、深色模式、捲動。
            Form {
                itemsSection
                tipSection
                resultSection
            }
            .appBackground()
            .navigationTitle("算小費")
            // 📘 往下滑就收鍵盤，不用自己寫 touchesBegan。
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                // 📘 .toolbar ≈ navigationItem.rightBarButtonItem
                //    裡面也可以寫 if：正在打字時顯示「完成」（收鍵盤），否則顯示「清除」。
                //    UIKit 要在 textFieldDidBeginEditing / DidEndEditing 裡手動換 barButtonItem。
                ToolbarItem(placement: .topBarTrailing) {
                    if isTyping {
                        Button("完成") { isTyping = false }
                            .bold()
                    } else {
                        Button("清除", action: reset)
                    }
                }
            }
        }
    }

    // MARK: - 各個區塊
    // 📘 把 body 拆成幾個小屬性，像把一個大場景拆成幾塊，比較好讀。

    private var itemsSection: some View {
        Section {
            // 📘 ForEach($items) { $item in … }
            //    ≈ UITableView 的 cellForRowAt，但不用 dequeue、不用 reloadData。
            //    `$item` 是「綁定」：輸入框改的就是陣列裡那一筆資料本身。
            ForEach($items) { $item in
                HStack {
                    TextField("金額", text: $item.priceText)
                        .keyboardType(.decimalPad)
                        .focused($isTyping)

                    // 📘 Stepper ≈ UIStepper，而且自己帶標籤。
                    Stepper("× \(item.quantity)", value: $item.quantity, in: 1...99)
                        .fixedSize()
                }
            }
            // 📘 .onDelete：左滑刪除，等於舊版 tableView(_:commit:forRowAt:)。
            .onDelete { offsets in
                items.remove(atOffsets: offsets)
            }

            Button("新增項目", systemImage: "plus.circle.fill") {
                items.append(TipItem())
            }
        } header: {
            Text("消費項目")
        } footer: {
            Text("輸入單價和數量，往左滑可以刪除項目。")
        }
    }

    private var tipSection: some View {
        Section("小費") {
            // 📘 Picker + .segmented ≈ UISegmentedControl。
            //    下面的 Stepper 也綁定同一個 tipPercent：按 Stepper 微調到 12%，
            //    分段按鈕會自動變成「都沒選」；點回 15%，Stepper 也跟著變。
            //    UIKit 要自己寫兩邊互相同步，這裡因為綁的是同一份資料，自動同步。
            Picker("常用比例", selection: $tipPercent) {
                ForEach(tipPresets, id: \.self) { percent in
                    Text("\(percent)%")
                }
            }
            .pickerStyle(.segmented)

            Stepper("小費 \(tipPercent)%", value: $tipPercent, in: 0...100)

            Stepper("分攤人數 \(people) 人", value: $people, in: 1...50)
        }
    }

    private var resultSection: some View {
        Section("結果") {
            // 📘 LabeledContent：左邊標題、右邊數值，等於 Right Detail 樣式的 cell。
            LabeledContent("小計", value: summary.subtotal.displayString)
            LabeledContent("小費（\(tipPercent)%）", value: summary.tip.displayString)
            LabeledContent("總計") {
                Text(summary.total.displayString)
                    .font(.title2.bold())
                    .foregroundStyle(.primary)
            }
            // 📘 在 body 裡可以直接寫 if：人數大於 1 才顯示這一列。
            //    UIKit 要設 isHidden 或改 numberOfRows。
            if people > 1 {
                LabeledContent("每人") {
                    Text(summary.perPerson.displayString)
                        .font(.title3.bold())
                        .foregroundStyle(.tint)
                }
            }
        }
    }

    private func reset() {
        items = [TipItem()]
        tipPercent = 10
        people = 1
        isTyping = false
    }
}

#Preview {
    TipView()
}
