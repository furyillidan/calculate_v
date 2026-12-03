//
//  ScanSheet.swift
//  CalculateMaster
//
//  📘 教學：掃描完跳出來的「確認」畫面。
//
//  商品頁截圖、價格標籤上的數字很多（原價、特價、折扣、單價…），全部自動猜一定會猜錯。
//  所以這裡先自動猜一次，再把讀到的每一行列出來，點一下就能改成「名稱／份量／價格」。
//  比自己打字快，也不怕填錯。
//

import SwiftUI

struct ScanSheet: View {
    let lines: [String]
    let onApply: (ProductFill) -> Void

    @Environment(\.dismiss) private var dismiss

    /// 每個欄位用的是第幾行（nil ＝ 還沒指定）。
    @State private var nameIndex: Int?
    @State private var specIndex: Int?
    @State private var priceIndex: Int?
    /// 使用者點了哪一行（跳出選單用）。
    @State private var selectedIndex: Int?

    init(lines: [String], onApply: @escaping (ProductFill) -> Void) {
        self.lines = lines
        self.onApply = onApply

        // 📘 @State 的初始值要在 init 裡設定時，寫 `_屬性 = State(initialValue:)`。
        //    （畫面第一次出現後就不會再用這個初始值，之後都是 SwiftUI 保管的值。）
        let guess = ScanGuess(lines: lines)
        _nameIndex = State(initialValue: guess.nameIndex)
        _specIndex = State(initialValue: guess.nameIndex)
        _priceIndex = State(initialValue: guess.priceIndex)
    }

    /// 依照目前指定的行，組出要填的資料。指定一改，這裡自動重算，上面的預覽就跟著變。
    private var fill: ProductFill {
        var fill = ProductFill()
        if let nameIndex {
            fill.name = ProductTitleParser.shortName(from: lines[nameIndex])
        }
        if let specIndex {
            let parsed = ProductTitleParser.parse(lines[specIndex])
            fill.size = parsed.size
            fill.unit = parsed.unit
            fill.count = parsed.count
        }
        if let priceIndex {
            fill.price = ScanGuess.price(in: lines[priceIndex])
        }
        return fill
    }

    var body: some View {
        NavigationStack {
            Group {
                if lines.isEmpty {
                    ContentUnavailableView(
                        "沒有讀到文字",
                        systemImage: "text.viewfinder",
                        description: Text("換一張清楚一點的照片，或讓文字在畫面中大一點再試試。")
                    )
                } else {
                    List {
                        previewSection
                        linesSection
                    }
                }
            }
            .navigationTitle("掃描結果")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("套用") {
                        onApply(fill)
                        dismiss()
                    }
                    .disabled(nameIndex == nil && specIndex == nil && priceIndex == nil)
                }
            }
            // 📘 confirmationDialog ≈ UIAlertController 的 .actionSheet 樣式。
            //    presenting: 把「點了哪一行」傳進去，按鈕裡就拿得到。
            .confirmationDialog(
                "這一行是…",
                isPresented: Binding(
                    get: { selectedIndex != nil },
                    set: { if !$0 { selectedIndex = nil } }
                ),
                titleVisibility: .visible,
                presenting: selectedIndex
            ) { index in
                Button("商品名稱") { nameIndex = index }
                Button("份量／件數") { specIndex = index }
                Button("名稱＋份量（同一行）") {
                    nameIndex = index
                    specIndex = index
                }
                Button("價格") { priceIndex = index }
            } message: { index in
                Text(lines[index])
            }
        }
    }

    private var previewSection: some View {
        Section {
            LabeledContent("名稱", value: fill.name ?? "—")
            LabeledContent("份量", value: specText)
            LabeledContent("價格", value: fill.price?.displayString ?? "—")
        } header: {
            Text("會填入")
        } footer: {
            Text("不對的話，點下面的文字重新指定。")
        }
    }

    private var linesSection: some View {
        Section("讀到的文字") {
            ForEach(lines.indices, id: \.self) { index in
                Button {
                    selectedIndex = index
                } label: {
                    HStack {
                        Text(lines[index])
                            .multilineTextAlignment(.leading)
                        Spacer()
                        roleTags(for: index)
                    }
                    // 📘 contentShape：讓整列（含 Spacer 的空白處）都點得到，不只文字本身。
                    .contentShape(.rect)
                }
                // 📘 List 裡的按鈕預設整行染成主色（橘色），看起來像連結、不好讀。
                //    .plain 樣式讓文字維持一般顏色。
                .buttonStyle(.plain)
            }
        }
    }

    /// 這一行目前被當成什麼，用小標籤標出來。
    private func roleTags(for index: Int) -> some View {
        HStack(spacing: 4) {
            if nameIndex == index { roleTag("名稱") }
            if specIndex == index { roleTag("份量") }
            if priceIndex == index { roleTag("價格") }
        }
    }

    /// 📘 參數寫成 LocalizedStringKey 而不是 String，roleTag("名稱") 傳進來的字才會被翻譯。
    ///    （參數是 String 的話，Text(text) 會當成「已經翻好的字」直接顯示。）
    ///
    /// 📘 不要取名叫 tag：View 本身就有 .tag(_:) 修飾器（Picker、TabView 用的）。
    ///    參數改成 LocalizedStringKey 之後，tag("名稱") 會被當成 self.tag("名稱")，
    ///    結果是把「整個畫面」貼上標籤再塞進這一列，畫面就整個重複一次。
    private func roleTag(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.caption2.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.tint.opacity(0.15), in: .capsule)
            .foregroundStyle(.tint)
    }

    private var specText: String {
        guard let size = fill.size, let unit = fill.unit else { return "—" }
        let count = fill.count ?? 1
        return count > 1
            ? "\(size.displayString) \(unit.symbol) × \(count)"
            : "\(size.displayString) \(unit.symbol)"
    }
}

/// 自動猜：哪一行是商品名稱、哪一行是價格。
///
/// 📘 跟畫面分開寫成純計算，才能單獨測試（跟 PriceComparison、ProductTitleParser 同一個原則）。
struct ScanGuess {
    let nameIndex: Int?
    let priceIndex: Int?

    init(lines: [String]) {
        // 名稱：有寫份量的行裡面，挑最長的（商品標題通常最長，而且會寫「600ml×24入」）。
        nameIndex = lines.indices
            .filter { ProductTitleParser.parse(lines[$0]).size != nil }
            .max { lines[$0].count < lines[$1].count }

        // 價格：第一個寫了「$」或「元」的行。實體標籤常常只有一個大數字，猜不到就讓使用者點。
        priceIndex = lines.indices.first { ProductTitleParser.parse(lines[$0]).price != nil }
    }

    /// 從一行文字拿出價格：有「$」「元」就用它，沒有的話用這行的第一個數字（例如標籤上的「129」）。
    static func price(in line: String) -> Double? {
        if let price = ProductTitleParser.parse(line).price {
            return price
        }
        let text = line.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? line
        guard let match = text.firstMatch(of: /\d[\d,]*(?:\.\d+)?/) else { return nil }
        return Double(match.output.replacingOccurrences(of: ",", with: ""))
    }
}

#Preview {
    ScanSheet(lines: [
        "可口可樂 原味 600ml×24入",
        "★ 4.9 已售出 2,345",
        "$399",
        "$459",
        "加入購物車",
    ]) { _ in }
}
