import SwiftUI
import Charts

/// 備考內容區塊：弱點清單、考卷成績與趨勢圖、里程碑倒數、科目名稱設定。
/// 弱點與成績各自以 JSON 陣列存 @AppStorage；科目名稱設定由父層傳入 Binding，
/// 改名會同步影響主畫面卡片、順序文字與通知（父層處理）。
struct ExamView: View {
    /// 兩科目前的顯示名稱（父層已套用空值 fallback）。
    let calculusName: String
    let linearAlgebraName: String
    /// 科目名稱原始設定值（空字串 = 用預設名），設定欄位直接綁這兩個。
    @Binding var calculusNameSetting: String
    @Binding var linearAlgebraNameSetting: String

    @AppStorage("weakPoints") private var weakPointsJSON = "[]"
    @State private var weakPoints: [WeakPoint] = []
    @State private var newWeakSubjectIndex = 0
    @State private var newWeakText = ""

    @AppStorage("examScores") private var examScoresJSON = "[]"
    @State private var examScores: [ExamScore] = []
    @State private var newExamSubjectIndex = 0
    @State private var newExamScore = 0
    @State private var newExamNote = ""

    @State private var loaded = false

    private let calendar = Calendar.current

    // MARK: - 里程碑

    private struct Milestone: Identifiable {
        let id: String      // 日期字串
        let date: Date
        let title: String
        let daysLeft: Int   // 負數 = 已過
    }

    private var milestones: [Milestone] {
        let definitions: [(Int, Int, Int, String)] = [
            (2027, 2, 1, "寒假檢查點"),
            (2027, 7, 1, "暑假檢查點"),
            (2027, 9, 1, "開學檢查點"),
            (2028, 2, 1, "寒假檢查點"),
            (2028, 7, 1, "甄試／考試路線決定"),
            (2028, 9, 1, "開學檢查點")
        ]
        let today = calendar.startOfDay(for: Date())
        return definitions.compactMap { year, month, day, title in
            guard let date = calendar.date(
                from: DateComponents(year: year, month: month, day: day)) else {
                return nil
            }
            let days = calendar.dateComponents(
                [.day], from: today, to: calendar.startOfDay(for: date)).day ?? 0
            return Milestone(id: String(format: "%04d-%02d-%02d", year, month, day),
                             date: date, title: title, daysLeft: days)
        }
    }

    private var nextMilestone: Milestone? {
        milestones.first { $0.daysLeft >= 0 }
    }

    // MARK: - 弱點清單

    /// 分組順序：目前兩科名稱在前，改名前留下的舊標籤接在後面。
    private var weakPointGroups: [(subject: String, items: [WeakPoint])] {
        var order = [calculusName, linearAlgebraName]
        for point in weakPoints where !order.contains(point.subject) {
            order.append(point.subject)
        }
        return order.compactMap { subject in
            let items = weakPoints.filter { $0.subject == subject }
            return items.isEmpty ? nil : (subject, items)
        }
    }

    private func addWeakPoint() {
        let text = newWeakText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        weakPoints.append(WeakPoint(
            id: UUID(),
            subject: newWeakSubjectIndex == 0 ? calculusName : linearAlgebraName,
            text: text,
            isResolved: false
        ))
        newWeakText = ""
        saveWeakPoints()
    }

    private func toggleWeakPoint(_ point: WeakPoint) {
        guard let index = weakPoints.firstIndex(where: { $0.id == point.id }) else { return }
        weakPoints[index].isResolved.toggle()
        saveWeakPoints()
    }

    private func deleteWeakPoint(_ point: WeakPoint) {
        weakPoints.removeAll { $0.id == point.id }
        saveWeakPoints()
    }

    private func saveWeakPoints() {
        if let data = try? JSONEncoder().encode(weakPoints),
           let text = String(data: data, encoding: .utf8) {
            weakPointsJSON = text
        }
    }

    // MARK: - 考卷成績

    /// 清單顯示用：日期新到舊。
    private var sortedExamScores: [ExamScore] {
        examScores.sorted { $0.date > $1.date }
    }

    /// 趨勢圖用：日期舊到新，x 軸用序號（第幾次考試）。
    private struct ExamPoint: Identifiable {
        let id: UUID
        let index: Int
        let subject: String
        let score: Int
    }

    private var examPoints: [ExamPoint] {
        examScores
            .sorted { $0.date < $1.date }
            .enumerated()
            .map { offset, exam in
                ExamPoint(id: exam.id, index: offset + 1,
                          subject: exam.subject, score: exam.score)
            }
    }

    private func addExamScore() {
        let parts = calendar.dateComponents([.year, .month, .day], from: Date())
        let todayKey = String(format: "%04d-%02d-%02d",
                              parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        examScores.append(ExamScore(
            id: UUID(),
            date: todayKey,
            subject: newExamSubjectIndex == 0 ? calculusName : linearAlgebraName,
            score: min(100, max(0, newExamScore)),
            note: newExamNote.trimmingCharacters(in: .whitespacesAndNewlines)
        ))
        newExamNote = ""
        saveExamScores()
    }

    private func deleteExamScore(_ exam: ExamScore) {
        examScores.removeAll { $0.id == exam.id }
        saveExamScores()
    }

    private func saveExamScores() {
        if let data = try? JSONEncoder().encode(examScores),
           let text = String(data: data, encoding: .utf8) {
            examScoresJSON = text
        }
    }

    private func loadData() {
        guard !loaded else { return }
        weakPoints = (try? JSONDecoder().decode([WeakPoint].self,
                                                from: Data(weakPointsJSON.utf8))) ?? []
        examScores = (try? JSONDecoder().decode([ExamScore].self,
                                                from: Data(examScoresJSON.utf8))) ?? []
        loaded = true
    }

    // MARK: - 畫面

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("備考內容")
                .font(.headline)

            milestoneSection
            Divider()
            weakPointSection
            Divider()
            examSection
            Divider()
            subjectNameSection
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .onAppear { loadData() }
    }

    private var milestoneSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("里程碑倒數")
                .font(.subheadline)
                .fontWeight(.semibold)
            if let next = nextMilestone {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(next.title)
                            .font(.headline)
                        Text(next.id)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    Spacer()
                    Text(next.daysLeft == 0 ? "就是今天" : "剩 \(next.daysLeft) 天")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(.tint)
                        .monospacedDigit()
                }
            }
            ForEach(milestones) { milestone in
                HStack(spacing: 6) {
                    Image(systemName: milestone.daysLeft < 0
                          ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(milestone.daysLeft < 0
                                         ? Color.green : Color.secondary)
                        .accessibilityHidden(true)
                    Text(milestone.id)
                        .monospacedDigit()
                    Text(milestone.title)
                    Spacer()
                    if milestone.daysLeft >= 0 {
                        Text("\(milestone.daysLeft) 天")
                            .monospacedDigit()
                    }
                }
                .font(.caption)
                .foregroundStyle(milestone.daysLeft < 0
                                 ? Color.secondary : Color.primary)
            }
        }
    }

    private var weakPointSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("弱點清單")
                .font(.subheadline)
                .fontWeight(.semibold)
            Picker("科目", selection: $newWeakSubjectIndex) {
                Text(calculusName).tag(0)
                Text(linearAlgebraName).tag(1)
            }
            .pickerStyle(.segmented)
            HStack(spacing: 8) {
                TextField("新的弱點，如：積分忘記 +C", text: $newWeakText)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                Button("新增") { addWeakPoint() }
                    .buttonStyle(.borderedProminent)
            }
            if weakPoints.isEmpty {
                Text("還沒有弱點紀錄。讀書或寫考卷時發現常犯的錯，記在這裡，讀之前先看一眼。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(weakPointGroups, id: \.subject) { group in
                    Text(group.subject)
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.secondary)
                    ForEach(group.items) { point in
                        HStack(spacing: 8) {
                            Button {
                                toggleWeakPoint(point)
                            } label: {
                                Image(systemName: point.isResolved
                                      ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(point.isResolved
                                                     ? Color.green : Color.secondary)
                            }
                            .accessibilityLabel(
                                point.isResolved
                                    ? "把弱點「\(point.text)」標回未解決"
                                    : "把弱點「\(point.text)」標為已解決")
                            Text(point.text)
                                .strikethrough(point.isResolved)
                                .foregroundStyle(point.isResolved
                                                 ? Color.secondary : Color.primary)
                            Spacer()
                            Button(role: .destructive) {
                                deleteWeakPoint(point)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .accessibilityLabel("刪除弱點「\(point.text)」")
                        }
                        .font(.subheadline)
                    }
                }
            }
        }
    }

    private var examSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("考卷成績")
                .font(.subheadline)
                .fontWeight(.semibold)
            Picker("科目", selection: $newExamSubjectIndex) {
                Text(calculusName).tag(0)
                Text(linearAlgebraName).tag(1)
            }
            .pickerStyle(.segmented)
            Stepper("分數 \(newExamScore)", value: $newExamScore, in: 0...100)
                .monospacedDigit()
            HStack(spacing: 8) {
                TextField("備註，如：練習考 3", text: $newExamNote)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                Button("新增") { addExamScore() }
                    .buttonStyle(.borderedProminent)
            }
            Text("日期自動記今天")
                .font(.caption)
                .foregroundStyle(.secondary)

            if examScores.count >= 2 {
                Chart(examPoints) { point in
                    LineMark(x: .value("第幾次", point.index),
                             y: .value("分數", point.score))
                        .foregroundStyle(by: .value("科目", point.subject))
                    PointMark(x: .value("第幾次", point.index),
                              y: .value("分數", point.score))
                        .foregroundStyle(by: .value("科目", point.subject))
                    RuleMark(y: .value("平均",
                                       Double(examScores.reduce(0) { $0 + $1.score })
                                           / Double(max(1, examScores.count))))
                        .foregroundStyle(.gray)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("平均 \(examScores.reduce(0) { $0 + $1.score } / max(1, examScores.count))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                }
                .chartYScale(domain: 0...100)
                .frame(height: 160)
            } else {
                Text("記滿 2 筆成績後，這裡會畫趨勢圖")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ForEach(sortedExamScores) { exam in
                HStack(spacing: 8) {
                    Text(exam.date)
                        .monospacedDigit()
                    Text(exam.subject)
                    if !exam.note.isEmpty {
                        Text(exam.note)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(exam.score)")
                        .fontWeight(.semibold)
                        .monospacedDigit()
                    Button(role: .destructive) {
                        deleteExamScore(exam)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel(
                        "刪除 \(exam.date) \(exam.subject) \(exam.score) 分的成績")
                }
                .font(.subheadline)
            }
        }
    }

    private var subjectNameSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("科目名稱設定")
                .font(.subheadline)
                .fontWeight(.semibold)
            TextField("第一科名稱（預設：微積分）", text: $calculusNameSetting)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
            TextField("第二科名稱（預設：線性代數）", text: $linearAlgebraNameSetting)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
            Text("留空就用預設名稱。改名會套用到卡片、順序文字與通知；每日各 60 分鐘目前固定，之後版本再開放調整。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
