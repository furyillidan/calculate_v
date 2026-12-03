//
//  CurrencyView.swift
//  CalculateMaster
//
//  📘 教學：對應舊版 calculate/transferVC.swift（storyboard 的「算匯率」場景）。
//
//  舊版 → 新版對照：
//    viewDidLoad 裡呼叫 getRter()          → `.task { … }`：畫面出現時執行，畫面消失時自動取消
//    兩欄 UIPickerView 選幣別               → 兩個選單（Picker .menu），中間一顆「對調」按鈕
//    coin1 / coin2 預設 1.0（沒轉滾輪就算錯）→ 直接記住幣別代碼，還會存起來，下次打開還是上次選的
//    按「計算」才換算                        → 邊打字邊換算
//    網路失敗跳 Alert，什麼都不能算           → 用手機裡上次的匯率，畫面上標示「離線」
//

import SwiftUI

struct CurrencyView: View {
    // 📘 @Observable 的 class 也用 @State 持有：代表「這個畫面擁有這個 store」。
    //    （舊寫法是 ObservableObject + @StateObject，iOS 17 以後用這個就好。）
    @State private var store = CurrencyStore()

    // 📘 @AppStorage ＝ 自動存進 UserDefaults 的 @State。
    //    舊版要自己寫 UserDefaults.standard.set(...) / string(forKey:)，這裡改了就自動存。
    @AppStorage("currency.from") private var fromCode = "JPY"
    @AppStorage("currency.to") private var toCode = "TWD"

    @State private var amountText = "100"
    @FocusState private var isTyping: Bool

    var body: some View {
        NavigationStack {
            // 📘 Group：把 if/else 的幾種畫面包起來，後面的修飾（navigationTitle 等）一次套用到全部。
            Group {
                if let rates = store.rates {
                    converter(rates: rates)
                } else if store.status == .failed {
                    noDataView
                } else {
                    ProgressView("正在取得最新匯率…")
                }
            }
            .navigationTitle("算匯率")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if isTyping {
                        Button("完成") { isTyping = false }
                            .bold()
                    }
                }
            }
            // 📘 .task：畫面出現時跑 async 程式（像 viewWillAppear 裡開一個網路請求），
            //    使用者切走時 SwiftUI 會自動取消，不用自己管理。
            .task {
                await store.refreshIfNeeded()
            }
        }
    }

    // MARK: - 換算畫面

    private func converter(rates: ExchangeRates) -> some View {
        Form {
            Section("換算") {
                HStack {
                    currencyPicker(selection: $fromCode)
                    TextField("0", text: $amountText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.title2.bold())
                        .focused($isTyping)
                        .frame(maxWidth: .infinity)
                }

                // 📘 對調按鈕：一行交換兩個值。withAnimation 讓畫面變化有動畫。
                Button("對調", systemImage: "arrow.up.arrow.down") {
                    withAnimation {
                        swap(&fromCode, &toCode)
                    }
                }
                .frame(maxWidth: .infinity)

                HStack {
                    currencyPicker(selection: $toCode)
                    Spacer()
                    Text(convertedText(rates: rates))
                        .font(.title2.bold())
                        .foregroundStyle(.tint)
                        // 📘 長按可以拷貝結果，舊版 UILabel 要自己加手勢和 UIMenuController。
                        .textSelection(.enabled)
                }
            }

            rateSection(rates: rates)
        }
        .scrollDismissesKeyboard(.interactively)
        // 📘 .refreshable：往下拉重新整理（UIRefreshControl），裡面直接寫 await。
        .refreshable {
            await store.refresh()
        }
    }

    private func rateSection(rates: ExchangeRates) -> some View {
        Section {
            if let rate = rates.convert(1, from: fromCode, to: toCode) {
                LabeledContent("1 \(fromCode)", value: "\(rate.rateString) \(toCode)")
            }
            if let rate = rates.convert(1, from: toCode, to: fromCode) {
                LabeledContent("1 \(toCode)", value: "\(rate.rateString) \(fromCode)")
            }
            LabeledContent("更新時間") {
                if store.status == .loading {
                    ProgressView()
                } else {
                    Text(rates.fetchedAt.formatted(date: .abbreviated, time: .shortened))
                }
            }
            if store.isOffline {
                Label("沒有連上網路，正在使用上次查到的匯率。", systemImage: "wifi.slash")
                    .foregroundStyle(.orange)
            }
        } header: {
            Text("匯率")
        } footer: {
            Text("匯率資料來自 RTER.info，僅供參考，實際金額以銀行或店家為準。往下拉可以重新整理。")
        }
    }

    /// 幣別選單：顯示「JPY 日圓」這樣的文字。
    private func currencyPicker(selection: Binding<String>) -> some View {
        Picker("幣別", selection: selection) {
            ForEach(Currency.all) { currency in
                Text("\(currency.code) \(currency.name)").tag(currency.code)
            }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .fixedSize()
    }

    private func convertedText(rates: ExchangeRates) -> String {
        guard let amount = NumberInput.parse(amountText),
              let result = rates.convert(amount, from: fromCode, to: toCode)
        else { return "—" }
        return result.displayString
    }

    // MARK: - 第一次開、又沒有網路

    private var noDataView: some View {
        // 📘 ContentUnavailableView 第二種寫法：可以加按鈕（actions）。
        ContentUnavailableView {
            Label("查不到匯率", systemImage: "wifi.slash")
        } description: {
            Text("第一次使用需要連上網路下載匯率，之後沒有網路也能用上次的匯率換算。")
        } actions: {
            Button("再試一次") {
                // 📘 按鈕的動作不是 async，要跑 async 程式就用 Task { } 包起來。
                Task { await store.refresh() }
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

private extension Double {
    /// 匯率顯示到小數 4 位（例如 1 JPY = 0.2047 TWD）。
    var rateString: String {
        formatted(.number.precision(.fractionLength(0...4)))
    }
}

#Preview {
    CurrencyView()
}
