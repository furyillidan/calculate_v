//
//  CameraPicker.swift
//  CalculateMaster
//
//  📘 教學：在 SwiftUI 裡用 UIKit 的畫面。
//
//  SwiftUI 沒有內建「拍照」的畫面，但 UIKit 有 UIImagePickerController。
//  UIViewControllerRepresentable 就是一個轉接頭：把 UIKit 的 view controller 包成 SwiftUI 的 View。
//
//    makeUIViewController  ＝ 建立 UIKit 的畫面（只呼叫一次）
//    updateUIViewController＝ SwiftUI 的資料變了要更新 UIKit 畫面時呼叫（這裡不需要）
//    Coordinator           ＝ 當 UIKit 的 delegate。UIKit 用 delegate 回報事件，SwiftUI 沒有，
//                            所以需要一個物件在中間接住，再轉給 SwiftUI。
//
//  你熟悉的 UIKit 寫法幾乎原封不動搬進來，這也是舊專案慢慢改成 SwiftUI 時最常用的技巧。
//

import SwiftUI
import UIKit

struct CameraPicker: UIViewControllerRepresentable {
    /// 拍好照片時呼叫。
    let onImage: (UIImage) -> Void

    @Environment(\.dismiss) private var dismiss

    /// 這台裝置有沒有相機（模擬器沒有）。
    static var isAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    @MainActor
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker

        init(parent: CameraPicker) {
            self.parent = parent
        }

        // 📘 跟 UIKit 時代一模一樣的 delegate 方法。
        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImage(image)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
