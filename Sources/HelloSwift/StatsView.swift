import SwiftUI

/// 統計與備份區塊：月曆熱力圖、本月統計、近 7 天完成率、匯出／匯入。
/// 只讀父層傳入的 records 與 restDaySet；匯入解析成功後透過 onImport
/// 把 BackupData 交回 ContentView 合併與保存，這裡不直接改資料。
struct StatsView: View {
    let records: [String: StudyRecord]
    let restDaySet: Set<String>
    /// 兩科顯示名稱（可自訂，父層已套用空值 fallback）。
    var calculusName: String = "微積分"
    var linearAlgebraName: String = "線性代數"
    let onImport: (BackupData) -> Void

    /// 顯示哪個月：0 = 本月、-1 = 上月、1 = 下月。
    @State private var monthOffset = 0
    @State private var importText = ""
    @State private var importMessage: String?

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    // MARK: - 月份計算

    /// 目前顯示月份的第一天。
    private var displayedMonthStart: Date {
        let now = Date()
        let startOfThisMonth = calendar.date(
            from: calendar.dateComponents([.year, .month], from: now)) ?? now
        return calendar.date(byAdding: .month, value: monthOffset,
                             to: startOfThisMonth) ?? startOfThisMonth
    }

    private var displayedYear: Int {
        calendar.component(.year, from: displayedMonthStart)
    }

    private var displayedMonth: Int {
        calendar.component(.month, from: displayedMonthStart)
    }

    private var daysInDisplayedMonth: Int {
        calendar.range(of: .day, in: .month, for: displayedMonthStart)?.count ?? 30
    }

    /// 月初空白格數：週一起算，1 號是週幾就空幾格。
    private var leadingBlanks: Int {
        StudyLogic.scheduleIndex(for: displayedMonthStart, calendar: calendar)
    }

    private func dateKey(year: Int, month: Int, day: Int) -> String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    private func dateKey(for date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return dateKey(year: parts.year ?? 0, month: parts.month ?? 0, day: parts.day ?? 0)
    }

    private func totalMinutes(onDay day: Int) -> Int {
        let key = dateKey(year: displayedYear, month: displayedMonth, day: day)
        guard let record = records[key] else { return 0 }
        return (record.calculusSeconds + record.linearAlgebraSeconds) / 60
    }

    // MARK: - 本月統計

    /// 顯示月份的兩科總秒數（key 前綴 yyyy-MM- 篩選）。
    private var monthSeconds: (calculus: Int, linearAlgebra: Int) {
        let prefix = String(format: "%04d-%02d-", displayedYear, displayedMonth)
        var calculus = 0
        var linearAlgebra = 0
        for (key, record) in records where key.hasPrefix(prefix) {
            calculus += record.calculusSeconds
            linearAlgebra += record.linearAlgebraSeconds
        }
        return (calculus, linearAlgebra)
    }

    /// 近 7 天完成率：讀滿 120 分鐘的天數／非休息日天數（今天也算）。
    private var lastSevenCompletion: (done: Int, total: Int) {
        var done = 0
        var total = 0
        for offset in 0..<7 {
            let date = calendar.date(byAdding: .day, value: -offset, to: Date()) ?? Date()
            let key = dateKey(for: date)
            if restDaySet.contains(key) { continue }
            total += 1
            let record = records[key]
            let seconds = (record?.calculusSeconds ?? 0) + (record?.linearAlgebraSeconds ?? 0)
            if seconds >= 2 * 60 * 60 { done += 1 }
        }
        return (done, total)
    }

    // MARK: - 匯出內容

    private var backupJSON: String {
        let backup = BackupData(records: records, restDays: Array(restDaySet).sorted())
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(backup),
              let text = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return text
    }

    private var backupCSV: String {
        var lines = ["date,calculus_minutes,linear_algebra_minutes,total_minutes,is_rest_day"]
        let keys = Set(records.keys).union(restDaySet).sorted()
        for key in keys {
            let record = records[key]
            let calculusMinutes = (record?.calculusSeconds ?? 0) / 60
            let linearAlgebraMinutes = (record?.linearAlgebraSeconds ?? 0) / 60
            let isRest = restDaySet.contains(key) ? "true" : "false"
            lines.append("\(key),\(calculusMinutes),\(linearAlgebraMinutes),"
                         + "\(calculusMinutes + linearAlgebraMinutes),\(isRest)")
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - 畫面

    /// 累計總秒數（全部紀錄），統計頁最上面先看到成就。
    private var totalStudiedSeconds: Int {
        records.values.reduce(0) { $0 + $1.calculusSeconds + $1.linearAlgebraSeconds }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("統計與備份")
                .font(.headline)

            if totalStudiedSeconds == 0 {
                Label("今晚讀完第一科，這裡就會亮起來", systemImage: "moon.stars.fill")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(String(format: "%.1f", Double(totalStudiedSeconds) / 3600))
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("小時累計")
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("累計讀書 \(totalStudiedSeconds / 3600) 小時 \(totalStudiedSeconds % 3600 / 60) 分鐘")
            }

            monthHeader
            heatmap
            monthStats
            completionRow

            Divider()
            exportSection
            Divider()
            importSection
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var monthHeader: some View {
        HStack {
            Button {
                monthOffset -= 1
            } label: {
                Image(systemName: "chevron.left")
            }
            .accessibilityLabel("上個月")
            Spacer()
            Text("\(displayedYear) 年 \(displayedMonth) 月")
                .font(.headline)
            Spacer()
            Button {
                monthOffset += 1
            } label: {
                Image(systemName: "chevron.right")
            }
            .disabled(monthOffset >= 0)
            .accessibilityLabel("下個月")
        }
    }

    private var heatmap: some View {
        VStack(spacing: 4) {
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(["一", "二", "三", "四", "五", "六", "日"], id: \.self) { label in
                    Text(label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(0..<(leadingBlanks + daysInDisplayedMonth), id: \.self) { index in
                    if index < leadingBlanks {
                        Color.clear
                            .frame(height: 40)
                            .accessibilityHidden(true)
                    } else {
                        dayCell(day: index - leadingBlanks + 1)
                    }
                }
            }
            Text("顏色越深讀越久（滿 120 分鐘最深），灰底「休」是休息日")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func dayCell(day: Int) -> some View {
        let key = dateKey(year: displayedYear, month: displayedMonth, day: day)
        let minutes = totalMinutes(onDay: day)
        let isRest = restDaySet.contains(key)
        let isToday = key == dateKey(for: Date())
        let ratio = min(1.0, Double(minutes) / 120.0)
        let fill: Color = isRest
            ? Color.gray.opacity(0.35)
            : minutes == 0
                ? Color.gray.opacity(0.12)
                : Color.accentColor.opacity(0.15 + 0.85 * ratio)
        return VStack(spacing: 1) {
            Text("\(day)")
                .font(.caption)
                .fontWeight(isToday ? .bold : .regular)
            if isRest {
                Text("休")
                    .font(.caption2)
            } else if minutes > 0 {
                Text("\(minutes)")
                    .font(.caption2)
            }
        }
        .foregroundStyle(ratio > 0.6 && !isRest ? Color.white : Color.primary)
        .frame(maxWidth: .infinity)
        .frame(height: 40)
        .background(fill, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            if isToday {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.green, lineWidth: 2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(displayedMonth) 月 \(day) 日\(isToday ? "，今天" : "")，"
            + (isRest ? "休息日" : minutes > 0 ? "讀了 \(minutes) 分鐘" : "沒有讀書紀錄"))
    }

    private var monthStats: some View {
        let calculusMinutes = monthSeconds.calculus / 60
        let linearAlgebraMinutes = monthSeconds.linearAlgebra / 60
        let totalSeconds = monthSeconds.calculus + monthSeconds.linearAlgebra
        let totalHours = Double(totalSeconds) / 3600.0
        let calculusRatio = totalSeconds > 0
            ? Double(monthSeconds.calculus) / Double(totalSeconds)
            : 0.5
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("本月總時數")
                Spacer()
                Text(String(format: "%.1f 小時", totalHours))
                    .fontWeight(.semibold)
                    .monospacedDigit()
            }
            GeometryReader { geometry in
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(Color.accentColor)
                        .frame(width: geometry.size.width * calculusRatio)
                    Rectangle()
                        .fill(Color.orange)
                        .frame(width: geometry.size.width * (1 - calculusRatio))
                }
            }
            .frame(height: 12)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            HStack {
                Label("\(calculusName) \(calculusMinutes) 分鐘", systemImage: "function")
                    .foregroundStyle(Color.accentColor)
                    .accessibilityLabel("\(calculusName)本月 \(calculusMinutes) 分鐘")
                Spacer()
                Label("\(linearAlgebraName) \(linearAlgebraMinutes) 分鐘",
                      systemImage: "square.grid.3x3.fill")
                    .foregroundStyle(Color.orange)
                    .accessibilityLabel("\(linearAlgebraName)本月 \(linearAlgebraMinutes) 分鐘")
            }
            .font(.subheadline)
            .monospacedDigit()
        }
    }

    private var completionRow: some View {
        let completion = lastSevenCompletion
        let percentText = completion.total > 0
            ? "\(Int((Double(completion.done) / Double(completion.total) * 100).rounded()))%"
            : "—"
        return HStack {
            Text("近 7 天完成率")
            Spacer()
            Text("\(completion.done)/\(completion.total) 天讀滿 120 分鐘（\(percentText)）")
                .fontWeight(.semibold)
                .monospacedDigit()
        }
        .font(.subheadline)
    }

    private var exportSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("匯出備份")
                .font(.subheadline)
                .fontWeight(.semibold)
            HStack(spacing: 12) {
                ShareLink(item: backupJSON) {
                    Label("分享 JSON", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
                ShareLink(item: backupCSV) {
                    Label("分享 CSV", systemImage: "tablecells")
                }
                .buttonStyle(.bordered)
            }
            Text("JSON 可再匯入還原；CSV 適合丟進試算表看")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var importSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("匯入備份")
                .font(.subheadline)
                .fontWeight(.semibold)
            TextEditor(text: $importText)
                .font(.system(.footnote, design: .monospaced))
                .autocorrectionDisabled()
                .noAutocapitalization()
                .frame(height: 100)
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.secondary.opacity(0.4), lineWidth: 1)
                }
            HStack {
                Button("匯入") {
                    importBackup()
                }
                .buttonStyle(.borderedProminent)
                if let message = importMessage {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Text("貼上先前匯出的 JSON；同日期取讀較久的那筆，休息日合併，不會蓋掉今天正在讀的進度")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func importBackup() {
        let trimmed = importText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let backup = try? JSONDecoder().decode(BackupData.self,
                                                     from: Data(trimmed.utf8)) else {
            importMessage = "匯入失敗：格式不正確，請貼上匯出的 JSON"
            return
        }
        onImport(backup)
        importMessage = "匯入成功，已合併 \(backup.records.count) 天紀錄"
        importText = ""
    }
}
