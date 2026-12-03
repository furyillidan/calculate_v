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
//

import SwiftUI

struct AverageView: View {
    // 📘 一開始就放兩個商品，因為「比價」至少要兩個。
    @State private var products: [Product] = [Product(), Product()]
    @FocusState private var isTyping: Bool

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
            TextField("名稱（選填，例如：大瓶裝）", text: product.name)
                .focused($isTyping)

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
                            Text(unit.rawValue).tag(unit)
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
            }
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
                Text(entry.unitPrice.displayString)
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

#Preview {
    AverageView()
}
