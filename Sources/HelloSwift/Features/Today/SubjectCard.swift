import SwiftUI

/// 一科的一列（簡潔版）：名稱、進度、剩餘時間、播放／暫停。
/// 次要操作（重設、手動補登）收進右上角選單，畫面只留主要動作。
/// 純顯示元件：計時狀態由父層 ContentView 保管，按鈕只透過 closure 通知父層。
struct SubjectCard: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let progressPlaceholder: String
    var accent: Color = .indigo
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
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.headline)
                    TextField(progressPlaceholder, text: $progress)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .autocorrectionDisabled()
                        .noAutocapitalization()
                }

                Spacer()

                if remainingSeconds == 0 {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.green)
                        .accessibilityLabel("\(title)完成")
                } else {
                    Text(timeText)
                        .font(.title3)
                        .fontWeight(.semibold)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .accessibilityLabel(
                            "\(title)剩餘 \(remainingSeconds / 60) 分 \(remainingSeconds % 60) 秒")
                    Button {
                        onToggle()
                    } label: {
                        Image(systemName: isRunning ? "pause.circle.fill" : "play.circle.fill")
                            .font(.largeTitle)
                    }
                    .accessibilityLabel(isRunning ? "暫停\(title)計時" : "開始\(title)計時")
                }

                Menu {
                    Button("已讀 +5 分") { onAdjust(-5 * 60) }
                    Button("已讀 -5 分") { onAdjust(5 * 60) }
                    Button("重設", role: .destructive) { onReset() }
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 44)
                }
                .accessibilityLabel("\(title)更多操作")
            }

            ProgressView(value: Double(totalSeconds - remainingSeconds),
                         total: Double(totalSeconds))
                .tint(accent)
                .accessibilityLabel("\(title)已讀進度")
                .accessibilityValue("已讀 \((totalSeconds - remainingSeconds) / 60) 分鐘")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
        }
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
