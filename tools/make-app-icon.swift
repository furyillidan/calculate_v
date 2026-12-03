// make-app-icon.swift
// 產生 App Icon（淺色、深色兩張 1024×1024）。不屬於 App 本身，不會被編譯進去。
//
// 用法（在專案根目錄）：
//   swiftc -o /tmp/make-app-icon tools/make-app-icon.swift
//   /tmp/make-app-icon CalculateMaster/Assets.xcassets/AppIcon.appiconset
//
// 想調整：切幾塊改 `slices`，拉出來的距離改 `pull`，刀子的位置改 drawKnife 的 tip（刀尖）和 end（刀柄尾端），
// 顏色改 rgb(0x……)。

import AppKit
import CoreGraphics

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

let slices = 6
let gap: CGFloat = 0.06
let radius: CGFloat = 330
let squash: CGFloat = 0.56
let height: CGFloat = 150
let cx: CGFloat = 482, cy: CGFloat = 600
let pulled = 2
let pull: CGFloat = 90
let startAngle: CGFloat = -.pi / 2 - .pi / CGFloat(slices)

struct Wedge { let a0: CGFloat; let a1: CGFloat; let mid: CGFloat; let ox: CGFloat; let oy: CGFloat }

func wedges() -> [Wedge] {
    (0..<slices).map { i in
        let a0 = startAngle + CGFloat(i) * 2 * .pi / CGFloat(slices) + gap / 2
        let a1 = a0 + 2 * .pi / CGFloat(slices) - gap
        let mid = (a0 + a1) / 2
        let d = i == pulled ? pull : 0
        return Wedge(a0: a0, a1: a1, mid: mid, ox: cos(mid) * d, oy: sin(mid) * d)
    }
}

func project(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> CGPoint {
    CGPoint(x: cx + x, y: cy + y * squash - z)
}

func path(_ w: Wedge, z: CGFloat, r: CGFloat = radius) -> CGPath {
    let p = CGMutablePath()
    p.move(to: project(w.ox, w.oy, z))
    for k in 0...48 {
        let a = w.a0 + (w.a1 - w.a0) * CGFloat(k) / 48
        p.addLine(to: project(w.ox + cos(a) * r, w.oy + sin(a) * r, z))
    }
    p.closeSubpath()
    return p
}


/// 刀子：從右上方切進蛋糕的縫裡（「砍價」的意思）。
func drawKnife(_ ctx: CGContext, cs: CGColorSpace, tip: CGPoint, end: CGPoint, dark: Bool) {
    let dx = end.x - tip.x, dy = end.y - tip.y
    let len = sqrt(dx * dx + dy * dy)
    let d = CGPoint(x: dx / len, y: dy / len)          // 刀尖 → 刀柄
    let n = CGPoint(x: -d.y, y: d.x)                    // 垂直方向
    func at(_ along: CGFloat, _ side: CGFloat) -> CGPoint {
        CGPoint(x: tip.x + d.x * along + n.x * side, y: tip.y + d.y * along + n.y * side)
    }
    let bladeLen = len * 0.58, bladeW: CGFloat = 84
    let handleStart = bladeLen + 18

    // 刀身
    let blade = CGMutablePath()
    blade.move(to: at(0, -6))
    blade.addLine(to: at(bladeLen, -bladeW * 0.5))                       // 刀背（直線）
    blade.addLine(to: at(bladeLen, bladeW * 0.5))
    blade.addQuadCurve(to: at(0, 4), control: at(bladeLen * 0.35, bladeW * 0.62)) // 刀刃（弧線）
    blade.closeSubpath()
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: -6, height: 16), blur: 22, color: rgb(dark ? 0x000000 : 0x7A3300, dark ? 0.6 : 0.4))
    ctx.addPath(blade); ctx.setFillColor(rgb(0xC9CFD6)); ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(blade); ctx.clip()
    let steel = CGGradient(colorsSpace: cs, colors: [rgb(0x8E98A3), rgb(0xF7F9FB), rgb(0xD5DAE0)] as CFArray, locations: [0, 0.45, 1])!
    ctx.drawLinearGradient(steel, start: at(bladeLen * 0.5, -bladeW * 0.5), end: at(bladeLen * 0.5, bladeW * 0.6), options: [])
    ctx.restoreGState()
    // 刀刃的亮線
    ctx.setStrokeColor(rgb(0xFFFFFF, 0.9)); ctx.setLineWidth(5); ctx.setLineCap(.round)
    ctx.move(to: at(bladeLen * 0.12, bladeW * 0.16))
    ctx.addQuadCurve(to: at(bladeLen * 0.92, bladeW * 0.42), control: at(bladeLen * 0.45, bladeW * 0.5))
    ctx.strokePath()

    // 護手
    let bolster = CGMutablePath()
    bolster.move(to: at(bladeLen, -bladeW * 0.56)); bolster.addLine(to: at(handleStart, -bladeW * 0.5))
    bolster.addLine(to: at(handleStart, bladeW * 0.5)); bolster.addLine(to: at(bladeLen, bladeW * 0.56)); bolster.closeSubpath()
    ctx.addPath(bolster); ctx.setFillColor(rgb(0x6F7882)); ctx.fillPath()

    // 刀柄（深咖啡色圓角）
    let hw: CGFloat = 64
    let handle = CGMutablePath()
    handle.move(to: at(handleStart, -hw / 2))
    handle.addLine(to: at(len - hw / 2, -hw / 2))
    handle.addQuadCurve(to: at(len - hw / 2, hw / 2), control: at(len + hw * 0.25, 0))
    handle.addLine(to: at(handleStart, hw / 2))
    handle.closeSubpath()
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: -4, height: 12), blur: 16, color: rgb(0x5A2400, dark ? 0.6 : 0.35))
    ctx.addPath(handle); ctx.setFillColor(rgb(dark ? 0x8A5A36 : 0x3B2416)); ctx.fillPath()
    ctx.restoreGState()
    ctx.setStrokeColor(rgb(0xFFFFFF, 0.18)); ctx.setLineWidth(6)
    ctx.move(to: at(handleStart + 14, -hw * 0.28)); ctx.addLine(to: at(len - hw * 0.6, -hw * 0.28)); ctx.strokePath()
    // 鉚釘
    for f: CGFloat in [0.28, 0.7] {
        let p = at(handleStart + (len - handleStart) * f, 0)
        ctx.setFillColor(rgb(0xF1E7DA))
        ctx.fillEllipse(in: CGRect(x: p.x - 9, y: p.y - 9, width: 18, height: 18))
    }
}

func render(dark: Bool, to file: String) {
    let S: CGFloat = 1024
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.translateBy(x: 0, y: S); ctx.scaleBy(x: 1, y: -1)

    // background
    let bg = dark ? [rgb(0x5A3214), rgb(0x24140A)] : [rgb(0xFFC93F), rgb(0xFF7B1C)]
    ctx.drawLinearGradient(CGGradient(colorsSpace: cs, colors: bg as CFArray, locations: [0, 1])!,
                           start: .zero, end: CGPoint(x: 0, y: S), options: [])

    // plate
    let plateR: CGFloat = 410
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 18), blur: 30, color: rgb(dark ? 0x000000 : 0xA34200, dark ? 0.5 : 0.35))
    ctx.setFillColor(rgb(dark ? 0xE9E1D8 : 0xFFFFFF))
    ctx.fillEllipse(in: CGRect(x: cx - plateR, y: cy - plateR * squash + 10, width: plateR * 2, height: plateR * 2 * squash))
    ctx.restoreGState()
    ctx.setFillColor(rgb(dark ? 0xD6CCC0 : 0xFFF1E2))
    ctx.fillEllipse(in: CGRect(x: cx - plateR + 40, y: cy - (plateR - 40) * squash + 10, width: (plateR - 40) * 2, height: (plateR - 40) * 2 * squash))

    // slices: back to front
    let ordered = wedges().sorted { ($0.oy + sin($0.mid) * radius * 0.5) < ($1.oy + sin($1.mid) * radius * 0.5) }
    for w in ordered {
        // soft contact shadow
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 8), blur: 16, color: rgb(0x6B2E00, 0.35))
        ctx.addPath(path(w, z: 0)); ctx.setFillColor(rgb(0xE8A24A)); ctx.fillPath()
        ctx.restoreGState()

        // extruded side: sponge / jam / sponge / cream
        var z: CGFloat = 0
        while z <= height {
            let t = z / height
            let color: CGColor
            switch t {
            case ..<0.08: color = rgb(0xE59B45)
            case ..<0.42: color = rgb(0xF6C46E)
            case ..<0.54: color = rgb(0xF0506E)
            case ..<0.82: color = rgb(0xF8CD7C)
            default: color = rgb(0xFFF4E6)
            }
            ctx.addPath(path(w, z: z)); ctx.setFillColor(color); ctx.fillPath()
            z += 1.5
        }

        // top: cream frosting with pink piping on the rim
        ctx.addPath(path(w, z: height)); ctx.setFillColor(rgb(0xFFF9F1)); ctx.fillPath()
        ctx.setStrokeColor(rgb(0xFF8FA8)); ctx.setLineWidth(16); ctx.setLineCap(.round)
        let rim = CGMutablePath()
        for k in 0...40 {
            let a = w.a0 + (w.a1 - w.a0) * CGFloat(k) / 40
            let p = project(w.ox + cos(a) * (radius - 22), w.oy + sin(a) * (radius - 22), height)
            k == 0 ? rim.move(to: p) : rim.addLine(to: p)
        }
        ctx.addPath(rim); ctx.strokePath()

        // cherry
        let cp0 = project(w.ox + cos(w.mid) * (radius * 0.66), w.oy + sin(w.mid) * (radius * 0.66), height)
        let cr: CGFloat = 35
        let cp = CGPoint(x: cp0.x, y: cp0.y - cr * 0.7)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 8), blur: 8, color: rgb(0x8A1A2A, 0.35))
        ctx.setFillColor(rgb(0xE5223C))
        ctx.fillEllipse(in: CGRect(x: cp.x - cr, y: cp.y - cr, width: cr * 2, height: cr * 2))
        ctx.restoreGState()
        ctx.setFillColor(rgb(0xFFFFFF, 0.8))
        ctx.fillEllipse(in: CGRect(x: cp.x - cr * 0.55, y: cp.y - cr * 0.6, width: cr * 0.45, height: cr * 0.32))
        ctx.setStrokeColor(rgb(0x4F7D1F)); ctx.setLineWidth(8); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: cp.x + 2, y: cp.y - cr + 4))
        ctx.addQuadCurve(to: CGPoint(x: cp.x + 28, y: cp.y - cr - 42), control: CGPoint(x: cp.x + 2, y: cp.y - cr - 30))
        ctx.strokePath()
    }

    // 刀子最後畫，蓋在蛋糕上面
    drawKnife(ctx, cs: cs, tip: CGPoint(x: 722, y: 468), end: CGPoint(x: 902, y: 150), dark: dark)

    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
}

let out = CommandLine.arguments[1]
render(dark: false, to: out + "/AppIcon-1024.png")
render(dark: true, to: out + "/AppIcon-1024-dark.png")
print("ok")
