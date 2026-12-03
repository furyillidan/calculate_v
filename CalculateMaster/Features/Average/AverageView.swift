//
//  AverageView.swift
//  CalculateMaster
//
//  📘 教學：對應舊版 calculate/AverageVC.swift（storyboard 的「算均價」場景）。
//
//  舊版 → 新版對照：
//    一個商品：名稱、價格、兩欄 1~10000 的 UIPickerView → 多個商品，每個一張卡片，數量用 Stepper
//    calBtnPress 算 price / (qty × pcs)               → PriceComparison 自動換算單位、排出便宜到貴
//    resultsLabel.text = String(format: "%.2f")       → 「比較結果」區塊即時更新，最便宜的標示出來
//    proudtNameTF.text = "產品名稱"（打字前要先刪掉）    → placeholder：灰字提示，不用刪
//    （新功能）                                        → 名稱欄位貼上商品名稱，自動填份量、單位、件數
//    （新功能）                                        → 「掃描」：拍價格標籤或選網購截圖，讀出文字再填入
//

import PhotosUI
import SwiftUI

/// 一次掃描的結果：掃的是哪張卡片、讀到哪些文字。
///
/// 📘 做成 Identifiable，就能用 `.sheet(item:)`：有值就跳出來，關掉時自動變回 nil。
private struct ScanSession: Identifiable {
    let id = UUID()
    let productID: Product.ID
    let lines: [String]
}

struct AverageView: View {
    // 📘 一開始就放兩個商品，因為「比價」至少要兩個。
    @State private var products: [Product] = ScreenshotDemo.products ?? [Product(), Product()]
    @FocusState private var isTyping: Bool

    // 掃描用的狀態
    /// 正在幫哪一張卡片掃描。
    @State private var scanTargetID: Product.ID?
    @State private var showCamera = false
    @State private var showPhotoPicker = false
    @State private var photoItem: PhotosPickerItem?
    @State private var isScanning = false
    @State private var scanSession: ScanSession?

    private var entries: [ComparisonEntry] {
        PriceComparison.entries(for: products)
    }

    var body: some View {
        NavigationStack {
            Form {
                resultSection

                // 📘 ForEach 不一定要在 Section 裡面：這裡每個商品自己就是一個 Section（一張卡片）。
                //    `$product` 是陣列裡那一筆的綁定，下面 `$product.priceText` 改的就是陣列裡的資料。
                //
                // ⚠️ 常見的坑：不要寫 `ForEach(products.indices)` 再用 `$products[index]`。
                //    刪除時 index 會錯位，畫面還在動畫時去讀已經不存在的 index 就會閃退。
                //    用 id 來認每一筆（Product 是 Identifiable）就沒有這個問題。
                ForEach($products) { $product in
                    productSection(product: $product)
                }

                Section {
                    Button("新增商品", systemImage: "plus.circle.fill") {
                        products.append(Product())
                    }
                }
            }
            .appBackground()
            .navigationTitle("算均價")
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if isTyping {
                        Button("完成") { isTyping = false }
                            .bold()
                    } else {
                        Button("清除") {
                            products = [Product(), Product()]
                        }
                    }
                }
            }
            // 📘 拍照：全螢幕蓋上 UIKit 的相機畫面（見 CameraPicker.swift）。
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker { image in
                    scan(image)
                }
                .ignoresSafeArea()
            }
            // 📘 選截圖：系統的照片選擇器。它在另一個程序裡執行，App 只拿得到使用者選的那張，
            //    所以「不需要」相簿權限，也不會跳詢問。（舊版 UIImagePickerController 選相簿要權限。）
            .photosPicker(isPresented: $showPhotoPicker, selection: $photoItem, matching: .images)
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                photoItem = nil
                Task {
                    // 📘 loadTransferable：把選到的照片讀成 Data（照片可能在 iCloud，所以是 async）。
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        scan(image)
                    }
                }
            }
            .onAppear {
                // 拍「掃描結果」截圖用（只有 Debug 版加上啟動參數才會發生）。
                if ScreenshotDemo.showsScan, scanSession == nil, let first = products.first {
                    scanSession = ScanSession(productID: first.id, lines: ScreenshotDemo.scanLines)
                }
            }
            .sheet(item: $scanSession) { session in
                ScanSheet(lines: session.lines) { fill in
                    apply(fill, to: session.productID)
                }
            }
            // 📘 overlay：在畫面上面再疊一層，辨識文字的時候顯示「讀取中」。
            .overlay {
                if isScanning {
                    ProgressView("正在讀取文字…")
                        .padding(24)
                        .background(.regularMaterial, in: .rect(cornerRadius: 16))
                }
            }
        }
    }

    // MARK: - 掃描

    /// 讀出圖片裡的文字，再跳出確認畫面。
    private func scan(_ image: UIImage) {
        guard let targetID = scanTargetID else { return }
        isScanning = true
        Task {
            // 讀不到（或出錯）就給空陣列，確認畫面會顯示「沒有讀到文字」。
            let lines = (try? await TextScanner.recognizeLines(in: image)) ?? []
            isScanning = false
            scanSession = ScanSession(productID: targetID, lines: lines)
        }
    }

    /// 掃描按鈕：點了跳出選單，選「拍價格標籤」或「選網購截圖」。
    private func scanMenu(for id: Product.ID) -> some View {
        // 📘 Menu ≈ UIButton 的 menu（iOS 14 的 UIMenu）：點一下跳出選項，不用另外做 action sheet。
        Menu {
            if CameraPicker.isAvailable {
                Button("拍價格標籤", systemImage: "camera") {
                    scanTargetID = id
                    showCamera = true
                }
            }
            Button("選網購截圖", systemImage: "photo") {
                scanTargetID = id
                showPhotoPicker = true
            }
        } label: {
            Label("掃描", systemImage: "text.viewfinder")
                .labelStyle(.iconOnly)
                .font(.title3)
        }
    }

    // MARK: - 比較結果

    private var resultSection: some View {
        Section {
            if entries.isEmpty {
                // 📘 還沒填完時顯示提示。SwiftUI 的 if/else 直接決定畫面上出現哪一個，
                //    UIKit 要兩個 view 都放好再切換 isHidden。
                Text("在下面輸入價格和份量，這裡會換算成同樣的單位，找出最划算的。")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(entries) { entry in
                    ResultRow(entry: entry)
                        // 📘 .listRowBackground ≈ cell.backgroundColor：最便宜的那列塗淡綠色。
                        .listRowBackground(entry.isCheapest ? Color.green.opacity(0.15) : nil)
                }
            }
        } header: {
            Text("比較結果")
        } footer: {
            if Set(entries.map(\.kind)).count > 1 {
                Text("重量、容量、個數不能互相比較，所以分開排名。")
            }
        }
    }

    // MARK: - 每個商品的輸入卡片

    /// 📘 用函式產生畫面也可以，跟 itemsSection 那種屬性寫法一樣，只是可以帶參數。
    private func productSection(product: Binding<Product>) -> some View {
        // 📘 Binding<Product> 就是 `$product` 的型別：「可以讀也可以改」的那一筆資料。
        //    product.wrappedValue 拿到值，product.priceText 拿到某個欄位的綁定。
        let id = product.wrappedValue.id
        let index = products.firstIndex { $0.id == id } ?? 0
        let name = PriceComparison.displayName(for: product.wrappedValue, at: index)
        let count = product.wrappedValue.count

        return Section {
            HStack {
                TextField("名稱，或貼上商品名稱", text: product.name)
                    .focused($isTyping)
                    // 📘 偵測「貼上」：一次多出好幾個字，通常是貼上來的（打字一次只會多一兩個字）。
                    //    這時候把整段拿去拆，找得到份量、件數或價格就自動填進去。
                    //
                    //    為什麼不用系統的 PasteButton？它是「安全貼上」按鈕，剪貼簿沒東西時是灰的、
                    //    外觀幾乎不能改，只有圖示時使用者看不懂。長按輸入框 → 貼上，是大家本來就會的操作，
                    //    也不會跳「允許貼上嗎？」的詢問（那是 App 自己去讀剪貼簿才會跳）。
                    .onChange(of: product.wrappedValue.name) { oldValue, newValue in
                        guard newValue.count - oldValue.count >= 4 else { return }
                        let fill = ProductFill(title: newValue)
                        if fill.size != nil || fill.count != nil || fill.price != nil {
                            apply(fill, to: id)
                        }
                    }

                scanMenu(for: id)
            }

            // 📘 LabeledContent 左邊放標題、右邊放任何畫面，這裡右邊放輸入框。
            LabeledContent("價格") {
                TextField("0", text: product.priceText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .focused($isTyping)
            }

            LabeledContent("每件份量") {
                HStack {
                    TextField("0", text: product.sizeText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .focused($isTyping)
                        // 📘 在 HStack 裡，TextField 預設只有內容那麼寬（這裡只有一個「0」），很難點到。
                        //    maxWidth: .infinity ＝ 「把剩下的空間都給我」，像 Auto Layout 裡把 hugging priority 調低。
                        .frame(maxWidth: .infinity)

                    // 📘 Picker + .menu：點一下跳出選單，取代舊版的 UIPickerView 滾輪。
                    //    選項直接由 MeasureUnit.allCases 產生，`.tag` 告訴 Picker 每個選項代表哪個值。
                    Picker("單位", selection: product.unit) {
                        ForEach(MeasureUnit.allCases) { unit in
                            Text(unit.symbol).tag(unit)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                }
            }

            Stepper("件數 \(count)", value: product.count, in: 1...999)
        } header: {
            HStack {
                Text(name)
                Spacer()
                // 📘 至少留兩個商品；超過兩個才顯示刪除按鈕。
                if products.count > 2 {
                    Button("刪除", systemImage: "trash", role: .destructive) {
                        products.removeAll { $0.id == id }
                    }
                    .labelStyle(.iconOnly)
                }
            }
        } footer: {
            if count > 1 {
                Text("例如一組 \(count) 瓶，每瓶的份量填在上面。")
            } else if index == 0 {
                Text("從購物網站拷貝商品名稱，貼到名稱欄位，或按右邊的掃描（價格標籤、網購截圖），份量和件數會自動填好。")
            }
        }
    }

    /// 把「貼上」或「掃描」得到的資料填進指定的卡片。
    ///
    /// 📘 只覆蓋「找得到」的欄位：例如名稱裡沒有價格，就保留使用者已經打的價格。
    ///    用 id 找卡片（不是 index），就算中間有卡片被刪掉也不會填錯。
    private func apply(_ fill: ProductFill, to id: Product.ID) {
        guard let index = products.firstIndex(where: { $0.id == id }) else { return }

        if let name = fill.name, !name.isEmpty {
            products[index].name = name
        }
        if let size = fill.size {
            // ⚠️ 用 inputString（沒有千分位），不能用 displayString：「2,000」讀回來會變成 2。
            products[index].sizeText = size.inputString
            products[index].count = fill.count ?? 1
        } else if let count = fill.count {
            products[index].count = count
        }
        if let unit = fill.unit {
            products[index].unit = unit
        }
        if let price = fill.price {
            products[index].priceText = price.inputString
        }
    }
}

// MARK: - 結果的一列

/// 📘 把一列拆成自己的 View，就像舊版自訂一個 UITableViewCell 子類別（xib + class），
///    只是這裡十幾行就寫完，而且同一個檔案就能預覽。
private struct ResultRow: View {
    let entry: ComparisonEntry

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.displayName)
                    .font(.headline)
                Text(entry.kind.basisLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(entry.unitPrice.unitPriceString)
                    .font(.title3.bold())
                    .monospacedDigit()

                if entry.isCheapest {
                    Label("最划算", systemImage: "crown.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.green)
                } else {
                    Text("貴 \(entry.percentMoreThanCheapest.formatted(.number.precision(.fractionLength(0))))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

private extension Double {
    /// 單價顯示：小於 1 的時候（例如美元每 100 ml 才 0.04）多顯示幾位，才看得出誰比較便宜。
    ///
    /// 📘 significantDigits ＝ 有效位數：0.04163 取 3 位 → 0.0416；12.345 還是照 displayString 顯示 12.35。
    var unitPriceString: String {
        self < 1 && self > 0
            ? formatted(.number.precision(.significantDigits(1...3)))
            : displayString
    }
}

#Preview {
    AverageView()
}
