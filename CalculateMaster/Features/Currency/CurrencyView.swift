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
//    資料來源 RTER.info                     → ExchangeRate-API（條款清楚，頁尾標示來源）
//    （新功能）                              → 刷卡手續費：算出刷卡實際大約會扣多少
//

import SwiftUI

struct CurrencyView: View {
    // 📘 @Observable 的 class 也用 @State 持有：代表「這個畫面擁有這個 store」。
    //    （舊寫法是 ObservableObject + @StateObject，iOS 17 以後用這個就好。）
    @State private var store = CurrencyStore()

    // 📘 @AppStorage ＝ 自動存進 UserDefaults 的 @State。
    //    舊版要自己寫 UserDefaults.standard.set(...) / string(forKey:)，這裡改了就自動存。
    @AppStorage("currency.from") private var fromCode = Currency.defaultFrom
    @AppStorage("currency.to") private var toCode = Currency.defaultTo

    // 📘 @AppStorage 也可以存 Bool、Double：刷卡設定改一次就記住，下次打開還在。
    @AppStorage("currency.cardFeeEnabled") private var cardFeeEnabled = false
    @AppStorage("currency.cardFeePercent") private var cardFeePercent = 1.5

    @State private var amountText = ScreenshotDemo.currencyAmount ?? "100"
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
            .appBackground()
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
                        // 📘 數字太長時縮小字體，不要斷成兩行（英文幣別名稱比較長，空間比較擠）。
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(.tint)
                        // 📘 長按可以拷貝結果，舊版 UILabel 要自己加手勢和 UIMenuController。
                        .textSelection(.enabled)
                }

                // 📘 開關打開才多一列。結果跟著打字、換幣別、調 % 一起即時更新，不用寫任何「更新」的程式。
                if cardFeeEnabled, let withFee = converted(rates: rates).map(withCardFee) {
                    LabeledContent("刷卡約扣") {
                        Text("\(withFee.displayString) \(toCode)")
                            .font(.title3.bold())
                            .textSelection(.enabled)
                    }
                }
            }

            cardFeeSection

            rateSection(rates: rates)
        }
        .scrollDismissesKeyboard(.interactively)
        // 📘 .refreshable：往下拉重新整理（UIRefreshControl），裡面直接寫 await。
        .refreshable {
            await store.refresh()
        }
    }

    // MARK: - 刷卡手續費

    private var cardFeeSection: some View {
        Section {
            // 📘 Toggle ≈ UISwitch。綁定一個 Bool，切換時 SwiftUI 自動重畫，
            //    UIKit 要 addTarget(_:action:for: .valueChanged) 再自己更新畫面。
            Toggle("加上海外刷卡手續費", isOn: $cardFeeEnabled.animation())

            if cardFeeEnabled {
                // 📘 Stepper 也能調 Double：step 設 0.1，每按一下加減 0.1%。
                Stepper(value: $cardFeePercent, in: 0...5, step: 0.1) {
                    Text("手續費 \(cardFeePercent.formatted(.number.precision(.fractionLength(1))))%")
                }
            }
        } header: {
            Text("刷卡")
        } footer: {
            if cardFeeEnabled {
                Text("台灣的信用卡在國外刷卡，通常會多收約 1.5% 手續費（國際組織 1% ＋ 發卡銀行 0.5%），實際依你的卡片為準。結帳時建議選「當地貨幣」付款，選台幣（DCC）通常會被多收一筆。")
            }
        }
    }

    /// 加上手續費：金額 × (1 + 手續費%)。
    private func withCardFee(_ amount: Double) -> Double {
        amount * (1 + cardFeePercent / 100)
    }

    private func rateSection(rates: ExchangeRates) -> some View {
        Section {
            if let rate = rates.convert(1, from: fromCode, to: toCode) {
                LabeledContent("1 \(fromCode)", value: "\(rate.rateString) \(toCode)")
            }
            if let rate = rates.convert(1, from: toCode, to: fromCode) {
                LabeledContent("1 \(toCode)", value: "\(rate.rateString) \(fromCode)")
            }
            LabeledContent("資料時間") {
                if store.status == .loading {
                    ProgressView()
                } else {
                    Text(rates.displayDate.formatted(date: .abbreviated, time: .shortened))
                }
            }
            if store.isOffline {
                Label("沒有連上網路，正在使用上次查到的匯率。", systemImage: "wifi.slash")
                    .foregroundStyle(.orange)
            }
        } header: {
            Text("匯率")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text("匯率每天更新一次，僅供參考，實際金額以銀行或店家為準。往下拉可以重新整理。")
                // 📘 Link：點了用 Safari 打開網址，等於 UIKit 的 UIApplication.shared.open(url)。
                //    資料來源的條款要求標示這行字並連到它的網站。
                Link("Rates By Exchange Rate API", destination: RateService.attributionURL)
            }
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

    /// 換算結果（輸入不是數字時是 nil）。
    private func converted(rates: ExchangeRates) -> Double? {
        guard let amount = NumberInput.parse(amountText) else { return nil }
        return rates.convert(amount, from: fromCode, to: toCode)
    }

    private func convertedText(rates: ExchangeRates) -> String {
        converted(rates: rates)?.displayString ?? "—"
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
