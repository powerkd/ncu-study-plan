import SwiftUI

/// 一科的卡片：標題、目前進度欄位、60 分鐘倒數顯示與按鈕。
/// 純顯示元件：計時狀態（剩餘秒數、是否運行）都由父層 ContentView 保管，
/// 按鈕只透過 closure 通知父層。這樣對調卡片順序時計時不會被重置。
struct SubjectCard: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let progressPlaceholder: String
    let remainingSeconds: Int
    let isRunning: Bool
    @Binding var progress: String
    let onToggle: () -> Void
    let onReset: () -> Void
    /// 手動補登／修正：參數是剩餘秒數的增減量（補登已讀 5 分鐘傳 -300）。
    let onAdjust: (Int) -> Void

    private let totalSeconds = 60 * 60

    private var timeText: String {
        String(format: "%02d:%02d", remainingSeconds / 60, remainingSeconds % 60)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .accessibilityLabel(title)
            Text(subtitle)
                .foregroundStyle(.secondary)

            TextField(progressPlaceholder, text: $progress)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .noAutocapitalization()

            Text(timeText)
                .font(.largeTitle)
                .fontWeight(.semibold)
                .monospacedDigit()
                .accessibilityLabel(
                    "\(title)剩餘 \(remainingSeconds / 60) 分 \(remainingSeconds % 60) 秒")

            ProgressView(value: Double(totalSeconds - remainingSeconds),
                         total: Double(totalSeconds))
                .accessibilityLabel("\(title)已讀進度")
                .accessibilityValue("已讀 \((totalSeconds - remainingSeconds) / 60) 分鐘")

            HStack {
                Button(isRunning ? "暫停" : "開始") {
                    onToggle()
                }
                .buttonStyle(.borderedProminent)
                .accessibilityLabel(isRunning ? "暫停\(title)計時" : "開始\(title)計時")

                Button("重設") {
                    onReset()
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("重設\(title)計時")

                Spacer()

                if remainingSeconds == 0 {
                    Label("完成", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .accessibilityLabel("\(title)完成")
                }
            }

            HStack(spacing: 8) {
                Text("手動補登")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("已讀 +5 分") {
                    onAdjust(-5 * 60)
                }
                .buttonStyle(.bordered)
                .font(.footnote)
                .accessibilityLabel("\(title)補登已讀 5 分鐘")
                Button("已讀 -5 分") {
                    onAdjust(5 * 60)
                }
                .buttonStyle(.bordered)
                .font(.footnote)
                .accessibilityLabel("\(title)已讀減少 5 分鐘")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}

extension View {
    /// 關閉自動大寫。textInputAutocapitalization 是 iOS 專屬 API，
    /// macOS（CI 的 swift build）沒有，用條件編譯包起來。
    @ViewBuilder
    func noAutocapitalization() -> some View {
        #if os(iOS)
        self.textInputAutocapitalization(.never)
        #else
        self
        #endif
    }
}
