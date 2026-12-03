//
//  SettingsView.swift
//  CalculateMaster
//
//  📘 教學：「設定」分頁：外觀（淺色／深色）、自願打賞（取代舊版底部的廣告 bar）、關於。
//
//  外觀：
//    舊版在 Info.plist 設 UIUserInterfaceStyle = Light，整個 App 鎖死淺色。
//    新版預設「跟隨系統」，使用者也可以在這裡自己選，選項用 @AppStorage 記住，
//    真正套用的地方在 CalculateMasterApp.swift 的 .preferredColorScheme(…)。
//
//  舊版 → 新版對照：
//    GADBannerView 放在每頁底部                 → 拿掉廣告，改在這一頁放打賞按鈕
//    （UIKit 時代做內購要寫的）                   → StoreKit 2
//      SKProductsRequest + delegate 抓商品       →   ProductView(id:) 自己去抓商品、顯示名稱和價格
//      SKPaymentQueue.add(payment) 買東西        →   ProductView 上的價格按鈕，點了就買
//      SKPaymentTransactionObserver 等結果       →   .onInAppPurchaseCompletion { … }（async，不用 delegate）
//      自己驗證收據（receipt）                    →   系統已經驗證好，結果是 .verified / .unverified
//
//  打賞用「消耗型」（Consumable）商品：可以重複買，不會解鎖任何功能。
//  商品要先在 App Store Connect 建立，ID 要跟下面 TipJar.productIDs 一模一樣。
//  在 Xcode 測試時，用專案根目錄的 CalculateMaster.storekit 假裝成 App Store，不用真的付錢。
//

import StoreKit
import SwiftUI

enum TipJar {
    /// 三種打賞金額。順序就是畫面上的順序。
    static let productIDs = [
        "com.inow.calculate.tip.small",
        "com.inow.calculate.tip.medium",
        "com.inow.calculate.tip.large",
    ]

    /// 📘 收尾沒處理完的交易。
    ///    例如家長要核准（Ask to Buy）、或付款途中 App 被關掉，交易會在之後才完成，
    ///    從 Transaction.updates 送過來。沒有 finish()，系統會一直重送。
    ///    （舊版要在 AppDelegate 一啟動就 SKPaymentQueue.default().add(observer)，是同一件事。）
    static func finishPendingTransactions() async {
        for await update in Transaction.updates {
            if case .verified(let transaction) = update {
                await transaction.finish()
            }
        }
    }
}

struct SettingsView: View {
    // 📘 跟 CalculateMasterApp 用同一個 key（"appearance"），兩邊讀寫的是同一份資料：
    //    這裡一改，App 那邊就跟著變，整個 App 立刻換顏色。不用 NotificationCenter 通知。
    @AppStorage("appearance") private var appearance: Appearance = .system
    @State private var showThanks = false

    /// nil ＝ 還在載入；空陣列 ＝ 載入失敗（沒網路、或商品還沒在 App Store Connect 上架）。
    ///
    /// 📘 為什麼寫 StoreKit.Product？因為「算均價」已經有一個我們自己的 `Product`（商品卡片）。
    ///    兩個型別同名時，在前面加模組名稱來分辨，就像 Objective-C 時代加 NS、UI 前綴的目的一樣。
    @State private var products: [StoreKit.Product]?

    var body: some View {
        NavigationStack {
            Form {
                Section("外觀") {
                    // 📘 Picker 的選項直接用 Appearance.allCases 產生，跟「算均價」的單位選單同一招。
                    Picker("外觀", selection: $appearance) {
                        ForEach(Appearance.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    Label {
                        Text("calculate master 沒有廣告、不收集資料，所有功能都免費。如果它幫你省到錢，歡迎請開發者吃點東西 🍰")
                    } icon: {
                        Image(systemName: "heart.fill")
                            .foregroundStyle(.pink)
                    }
                }

                tipSection

                Section("關於") {
                    LabeledContent("版本", value: Self.version)
                    LabeledContent("匯率資料") {
                        Link("ExchangeRate-API", destination: RateService.attributionURL)
                    }
                }
            }
            .appBackground()
            .navigationTitle("設定")
            // 📘 買完的結果會送到這裡。三層包裝，一層一層拆開：
            //    Result（有沒有出錯）→ PurchaseResult（成功／取消／等待核准）→ VerificationResult（Apple 驗證過沒）
            .onInAppPurchaseCompletion { _, result in
                if case .success(.success(let verification)) = result,
                   case .verified(let transaction) = verification {
                    // 📘 一定要 finish()，告訴 App Store「東西給了」。消耗型商品不 finish 就不能再買一次。
                    await transaction.finish()
                    showThanks = true
                }
            }
            // 📘 .alert 綁一個 Bool：設成 true 就跳出來，按下按鈕自動變回 false。
            //    UIKit 要建 UIAlertController、addAction、再 present。
            .alert("謝謝你的支持！", isPresented: $showThanks) {
                Button("不客氣") {}
            } message: {
                Text("你的打賞會讓這個 App 繼續更新下去。")
            }
        }
    }

    private var tipSection: some View {
        Section {
            // 📘 ProductView 也可以只給 ID，讓它自己抓。但抓不到時它會一直顯示灰色方塊，看起來像壞掉。
            //    所以這裡先用 Product.products(for:) 自己抓（≈ 舊版的 SKProductsRequest），
            //    再把抓到的商品交給 ProductView 顯示，抓不到就顯示一行說明。
            if let products {
                if products.isEmpty {
                    Label("目前連不上 App Store，晚點再試試。", systemImage: "wifi.slash")
                        .foregroundStyle(.secondary)
                } else {
                    // 📘 ProductView：顯示名稱、說明、在地價格（NT$、¥…），點價格就跳出購買視窗。
                    ForEach(products) { product in
                        ProductView(product) {
                            Image(systemName: Self.icon(for: product.id))
                                .font(.title2)
                                .foregroundStyle(.tint)
                        }
                        .productViewStyle(.compact)
                    }
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity)
            }
        } header: {
            Text("請開發者吃點東西")
        } footer: {
            Text("打賞完全自願，不會解鎖任何功能。")
        }
        .task {
            await loadProducts()
        }
    }

    private func loadProducts() async {
        let loaded = (try? await StoreKit.Product.products(for: TipJar.productIDs)) ?? []
        // 📘 App Store 回傳的順序不固定，照我們自己定的順序排（小 → 大）。
        products = loaded.sorted {
            (TipJar.productIDs.firstIndex(of: $0.id) ?? 0) < (TipJar.productIDs.firstIndex(of: $1.id) ?? 0)
        }
    }

    private static func icon(for productID: String) -> String {
        switch productID {
        case "com.inow.calculate.tip.small": "cup.and.saucer.fill"
        case "com.inow.calculate.tip.medium": "birthday.cake.fill"
        default: "fork.knife"
        }
    }

    /// 📘 版本號從 Info.plist 讀，也就是 Build Settings 的 MARKETING_VERSION（4.0）。
    private static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }
}

#Preview {
    SettingsView()
}
