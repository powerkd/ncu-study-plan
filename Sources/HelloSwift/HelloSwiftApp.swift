import SwiftUI

// @main 只在 iOS 啟用：macOS 上 swift test 連結測試執行檔時，
// 若同時有 @main 會和 XCTest 的 main 重複定義導致連結失敗。
#if os(iOS)
@main
#endif
struct HelloSwiftApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
