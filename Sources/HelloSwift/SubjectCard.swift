import SwiftUI
import Combine

/// 一科的卡片：標題、目前進度欄位、60 分鐘倒數計時器。
/// 剩餘秒數和進度文字都由父層保管，這裡用 @Binding 借來讀寫。
struct SubjectCard: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let progressPlaceholder: String
    @Binding var remainingSeconds: Int
    @Binding var progress: String

    private let totalSeconds = 60 * 60
    @State private var isRunning = false

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var timeText: String {
        String(format: "%02d:%02d", remainingSeconds / 60, remainingSeconds % 60)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: systemImage)
                .font(.headline)
            Text(subtitle)
                .foregroundStyle(.secondary)

            TextField(progressPlaceholder, text: $progress)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)

            Text(timeText)
                .font(.largeTitle)
                .fontWeight(.semibold)
                .monospacedDigit()

            ProgressView(value: Double(totalSeconds - remainingSeconds),
                         total: Double(totalSeconds))

            HStack {
                Button(isRunning ? "暫停" : "開始") {
                    if remainingSeconds == 0 {
                        remainingSeconds = totalSeconds
                    }
                    isRunning.toggle()
                }
                .buttonStyle(.borderedProminent)

                Button("重設") {
                    isRunning = false
                    remainingSeconds = totalSeconds
                }
                .buttonStyle(.bordered)

                Spacer()

                if remainingSeconds == 0 {
                    Label("完成", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .onReceive(timer) { _ in
            guard isRunning, remainingSeconds > 0 else { return }
            remainingSeconds -= 1
            if remainingSeconds == 0 {
                isRunning = false
            }
        }
    }
}
