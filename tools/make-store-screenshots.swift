//
//  make-store-screenshots.swift
//  把模擬器截的原圖（AppStore/screenshots/raw/*.png）加上橘色背景和標題，做成 App Store 用的宣傳截圖。
//
//  用法（在專案根目錄）：
//    swiftc -o /tmp/make-store-screenshots tools/make-store-screenshots.swift
//    /tmp/make-store-screenshots AppStore/screenshots/raw AppStore/screenshots
//    /tmp/make-store-screenshots AppStore/screenshots/raw-en AppStore/screenshots/en en   ← 英文版
//
//  輸出尺寸 1320 × 2868（6.9 吋 iPhone），App Store Connect 會自動縮給其他尺寸用。
//  想改標題：改下面的 captions。
//

import AppKit

let chineseCaptions: [(file: String, title: String, subtitle: String)] = [
    ("1-average", "哪個最划算，一眼看出來", "自動換算 g、kg、ml、L，最便宜的直接標出來"),
    ("2-scan", "拍一下，價格份量自動填", "價格標籤、網購截圖都能掃"),
    ("3-currency", "出國刷卡，先算清楚", "含海外手續費，沒網路也能換算"),
    ("4-tip", "小費、分帳一次搞定", "每個人要付多少，馬上算好"),
    ("5-average-dark", "深色模式也好看", "沒有廣告，不收集任何資料"),
]

let englishCaptions: [(file: String, title: String, subtitle: String)] = [
    ("1-average", "Spot the Best Deal", "g, kg, ml and L converted for you"),
    ("2-scan", "Snap It, Fill It", "Scan price tags or shopping screenshots"),
    ("3-currency", "Know Before You Pay", "Card fees included, works offline"),
    ("4-tip", "Tips and Splits, Done", "See what each person pays"),
    ("5-average-dark", "Beautiful in Dark Mode", "No ads, no data collected"),
]

let width = 1320, height = 2868
let args = CommandLine.arguments
let isEnglish = args.count > 3 && args[3] == "en"
let captions = isEnglish ? englishCaptions : chineseCaptions
let inputDir = URL(fileURLWithPath: args.count > 1 ? args[1] : "AppStore/screenshots/raw")
let outputDir = URL(fileURLWithPath: args.count > 2 ? args[2] : "AppStore/screenshots")

func rgb(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func drawCentered(_ text: String, font: NSFont, color: NSColor, topY: CGFloat, in ctx: CGContext) -> CGFloat {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    let attributed = NSAttributedString(string: text, attributes: [
        .font: font, .foregroundColor: color, .paragraphStyle: paragraph,
    ])
    let box = CGRect(x: 80, y: 0, width: CGFloat(width) - 160, height: 400)
    let size = attributed.boundingRect(with: box.size, options: [.usesLineFragmentOrigin]).size
    // CoreGraphics 的原點在左下角，所以「離上面 topY」要換算成 y = 高 - topY - 文字高。
    let rect = CGRect(x: box.minX, y: CGFloat(height) - topY - size.height, width: box.width, height: size.height)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    attributed.draw(with: rect, options: [.usesLineFragmentOrigin])
    NSGraphicsContext.restoreGraphicsState()
    return size.height
}

let cs = CGColorSpace(name: CGColorSpace.sRGB)!
try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

for caption in captions {
    let inputURL = inputDir.appending(path: caption.file + ".png")
    guard let source = NSImage(contentsOf: inputURL)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        print("找不到 \(inputURL.path)，跳過")
        continue
    }
    let dark = caption.file.hasSuffix("dark")

    let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

    // 背景：跟 App 圖示同一組顏色（深色那張用深咖啡色）
    let colors = dark ? [rgb(0x5A3214), rgb(0x24140A)] : [rgb(0xFFC93F), rgb(0xFF7B1C)]
    let gradient = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: height), end: CGPoint(x: 0, y: 0), options: [])

    // 標題 + 副標題
    // 英文用系統字體（SF Pro），中文用蘋方。
    let titleFont = isEnglish ? NSFont.systemFont(ofSize: 104, weight: .bold)
        : NSFont(name: "PingFangTC-Semibold", size: 104) ?? .boldSystemFont(ofSize: 104)
    let subtitleFont = isEnglish ? NSFont.systemFont(ofSize: 52, weight: .regular)
        : NSFont(name: "PingFangTC-Regular", size: 52) ?? .systemFont(ofSize: 52)
    let titleHeight = drawCentered(caption.title, font: titleFont, color: .white, topY: 190, in: ctx)
    _ = drawCentered(caption.subtitle, font: subtitleFont, color: NSColor.white.withAlphaComponent(0.92),
                     topY: 190 + titleHeight + 28, in: ctx)

    // 截圖：縮小、圓角、陰影，放在下方
    let shotWidth: CGFloat = 1010
    let shotHeight = shotWidth * CGFloat(source.height) / CGFloat(source.width)
    let shotRect = CGRect(x: (CGFloat(width) - shotWidth) / 2, y: CGFloat(height) - 590 - shotHeight,
                          width: shotWidth, height: shotHeight)
    let corner: CGFloat = 96
    let path = CGPath(roundedRect: shotRect, cornerWidth: corner, cornerHeight: corner, transform: nil)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -24), blur: 60, color: rgb(0x000000, dark ? 0.6 : 0.3))
    ctx.addPath(path); ctx.setFillColor(rgb(0x000000)); ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(path); ctx.clip()
    ctx.draw(source, in: shotRect)
    ctx.restoreGState()

    // 細邊框，像手機外框
    ctx.addPath(path)
    ctx.setStrokeColor(rgb(dark ? 0x8A5A36 : 0xFFFFFF, 0.9))
    ctx.setLineWidth(10)
    ctx.strokePath()

    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    let outputURL = outputDir.appending(path: caption.file + ".png")
    try rep.representation(using: .png, properties: [:])!.write(to: outputURL)
    print("✓ \(outputURL.lastPathComponent)")
}
