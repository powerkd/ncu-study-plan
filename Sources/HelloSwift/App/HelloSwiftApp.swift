import SwiftUI

// @main 只在 iOS 啟用：macOS 上 swift test 連結測試執行檔時，
// 若同時有 @main 會和 XCTest 的 main 重複定義導致連結失敗。
#if os(iOS)
@main
#endif
struct HelloSwiftApp: App {
    /// 外觀模式：system = 跟隨系統、light = 淺色、dark = 深色。
    /// ContentView 的切換 Picker 寫同一個 key，這裡讀來套用全域。
    @AppStorage("appearanceMode") private var appearanceMode = "system"

    private var preferredColorScheme: ColorScheme? {
        switch appearanceMode {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(preferredColorScheme)
                // 夜訊主題色：靛藍（夜空），全 app 按鈕與選中分頁統一。
                .tint(.indigo)
        }
    }
}
