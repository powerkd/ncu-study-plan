import SwiftUI
import Charts

struct ContentView: View {
    @State private var isWorkDay = false
    @State private var calculusRemaining = 60 * 60
    @State private var linearAlgebraRemaining = 60 * 60

    /// 手動對調今日順序的覆寫開關，只影響今天這次開啟，不保存。
    @State private var orderSwapped = false

    /// 每科目前進度文字，存在偏好設定裡，關掉 app 還在。
    @AppStorage("calculusProgress") private var calculusProgress = ""
    @AppStorage("linearAlgebraProgress") private var linearAlgebraProgress = ""

    @AppStorage("studyRecords") private var recordsJSON = "{}"
    @State private var records: [String: StudyRecord] = [:]
    @State private var loaded = false

    private var studiedSeconds: Int {
        2 * 60 * 60 - calculusRemaining - linearAlgebraRemaining
    }

    private var allDone: Bool {
        calculusRemaining == 0 && linearAlgebraRemaining == 0
    }

    /// 依日期決定今天哪科先：以 2026-12-21（微積分先）為錨點，
    /// 相差偶數天微積分先，奇數天線性代數先，逐日對調。
    private var calculusFirstByDate: Bool {
        let calendar = Calendar.current
        let anchor = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21)) ?? Date()
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: anchor),
            to: calendar.startOfDay(for: Date())
        ).day ?? 0
        return days % 2 == 0
    }

    /// 實際顯示的順序：日期決定，再套用手動對調覆寫。
    private var calculusFirst: Bool {
        orderSwapped ? !calculusFirstByDate : calculusFirstByDate
    }

    private var orderText: String {
        calculusFirst
            ? "今日順序：微積分 → 線性代數"
            : "今日順序：線性代數 → 微積分"
    }

    private func dateKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private var lastSevenDays: [DayStat] {
        let calendar = Calendar.current
        let weekdayLabels = ["日", "一", "二", "三", "四", "五", "六"]
        return (0..<7).reversed().map { offset in
            let date = calendar.date(byAdding: .day, value: -offset, to: Date()) ?? Date()
            let key = dateKey(for: date)
            let record = records[key]
            let total = (record?.calculusSeconds ?? 0) + (record?.linearAlgebraSeconds ?? 0)
            let weekday = calendar.component(.weekday, from: date)
            return DayStat(id: key,
                           label: weekdayLabels[weekday - 1],
                           minutes: total / 60,
                           isToday: offset == 0)
        }
    }

    private func loadRecords() {
        guard !loaded else { return }
        records = (try? JSONDecoder().decode([String: StudyRecord].self,
                                             from: Data(recordsJSON.utf8))) ?? [:]
        loaded = true
        if let today = records[dateKey(for: Date())] {
            calculusRemaining = max(0, 60 * 60 - today.calculusSeconds)
            linearAlgebraRemaining = max(0, 60 * 60 - today.linearAlgebraSeconds)
        }
    }

    private func saveToday() {
        guard loaded else { return }
        records[dateKey(for: Date())] = StudyRecord(
            calculusSeconds: 60 * 60 - calculusRemaining,
            linearAlgebraSeconds: 60 * 60 - linearAlgebraRemaining
        )
        if let data = try? JSONEncoder().encode(records),
           let text = String(data: data, encoding: .utf8) {
            recordsJSON = text
        }
    }

    private var calculusCard: some View {
        SubjectCard(title: "微積分",
                    subtitle: "Stewart 微積分 · 60 分鐘",
                    systemImage: "function",
                    progressPlaceholder: "目前進度，如 Stewart 11.8",
                    remainingSeconds: $calculusRemaining,
                    progress: $calculusProgress)
    }

    private var linearAlgebraCard: some View {
        SubjectCard(title: "線性代數",
                    subtitle: "《基礎線性代數》 · 60 分鐘",
                    systemImage: "square.grid.3x3.fill",
                    progressPlaceholder: "目前進度，如 第 2 章 p.28",
                    remainingSeconds: $linearAlgebraRemaining,
                    progress: $linearAlgebraProgress)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(spacing: 8) {
                    Image(systemName: "swift")
                        .font(.system(size: 36))
                        .foregroundStyle(.tint)
                    Text("通訊所讀書計畫")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    Text("每天 2 小時，微積分＋線性代數")
                        .foregroundStyle(.secondary)
                }

                Picker("今天", selection: $isWorkDay) {
                    Text("沒打工").tag(false)
                    Text("打工日").tag(true)
                }
                .pickerStyle(.segmented)

                Label(isWorkDay ? "今晚 23:00–01:00" : "今晚 20:00–22:00",
                      systemImage: "clock")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.accentColor.opacity(0.15),
                                in: RoundedRectangle(cornerRadius: 16))

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("今日進度")
                            .font(.headline)
                        Spacer()
                        if allDone {
                            Label("今日完成", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                                .font(.headline)
                        } else {
                            Text("已讀 \(studiedSeconds / 60) / 120 分鐘")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                    ProgressView(value: Double(studiedSeconds),
                                 total: Double(2 * 60 * 60))
                        .tint(.green)
                }

                HStack {
                    Label(orderText, systemImage: "arrow.left.arrow.right")
                        .font(.subheadline)
                    Spacer()
                    Button("對調今日順序") {
                        orderSwapped.toggle()
                    }
                    .buttonStyle(.bordered)
                    .font(.subheadline)
                }

                if calculusFirst {
                    calculusCard
                    linearAlgebraCard
                } else {
                    linearAlgebraCard
                    calculusCard
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("近 7 天")
                        .font(.headline)
                    Chart(lastSevenDays) { day in
                        BarMark(x: .value("星期", day.label),
                                y: .value("分鐘", day.minutes))
                            .foregroundStyle(day.isToday ? Color.green : Color.accentColor)
                    }
                    .chartYScale(domain: 0...120)
                    .frame(height: 160)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
            }
            .padding()
        }
        .onAppear { loadRecords() }
        .onChange(of: calculusRemaining) { _, _ in saveToday() }
        .onChange(of: linearAlgebraRemaining) { _, _ in saveToday() }
    }
}
