//
//  TextScanner.swift
//  CalculateMaster
//
//  📘 教學：用 Apple 的 Vision 框架，把圖片裡的文字讀出來（OCR）。
//
//  - 全部在手機上跑，不用連網、不用付費 API，照片也不會傳到任何地方。
//  - 認得繁體中文和英文，跟「原況文字」（照片裡可以直接選字）是同一套技術。
//  - iOS 18 有新的 Swift 寫法（RecognizeTextRequest），但我們最低支援 iOS 17，
//    所以用 VNRecognizeTextRequest，兩個都能跑。
//

import UIKit
import Vision

enum TextScanner {
    /// 讀出圖片裡的每一行字，由上到下排好。
    static func recognizeLines(in image: UIImage) async throws -> [String] {
        guard let cgImage = image.cgImage else { return [] }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)

        // 📘 文字辨識要花零點幾秒到一兩秒，放到背景執行，畫面才不會卡住。
        //    Task.detached ＝ 不在主執行緒跑的工作（UIKit 時代寫 DispatchQueue.global().async）。
        return try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate          // 慢一點但準很多
            request.recognitionLanguages = ["zh-Hant", "en-US"]
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation)
            try handler.perform([request])

            // 📘 Vision 回傳的順序不固定，自己照位置排：由上到下，同一行由左到右。
            //    注意 Vision 的座標原點在「左下角」，所以 y 越大越上面（跟 UIKit 相反）。
            let observations = (request.results ?? []).sorted { a, b in
                let ay = a.boundingBox.midY, by = b.boundingBox.midY
                if abs(ay - by) > 0.01 { return ay > by }
                return a.boundingBox.minX < b.boundingBox.minX
            }
            return observations.compactMap { $0.topCandidates(1).first?.string }
        }.value
    }
}

private extension CGImagePropertyOrientation {
    /// UIImage 的方向 → Vision 要的方向。相機拍的照片常常是「轉 90 度存的」，不轉會讀不到字。
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
