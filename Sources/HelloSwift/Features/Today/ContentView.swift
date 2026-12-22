import SwiftUI
import Charts
import Combine
#if os(iOS)
import UIKit
#endif

struct ContentView: View {
    /// 今日打工判定覆寫：0 = 依班表、1 = 沒打工、2 = 打工日。
    /// 只影響今天這次開啟，不保存；平常放 0，班表決定一切。
    @State private var workOverride = 0

    /// 每週班表 JSON [Bool]，index 0 = 週一 … 6 = 週日，true = 打工。
    @AppStorage("weeklySchedule") private var weeklyScheduleJSON = "[false,false,false,false,false,false,false]"
    @State private var weeklySchedule: [Bool] = Array(repeating: false, count: 7)

    /// 開始提醒開關（預設關，開啟時才要通知權限並排每週提醒）。
    @AppStorage("startReminderEnabled") private var startReminderEnabled = false

    /// 外觀模式：system = 跟隨系統、light = 淺色、dark = 深色。
    /// HelloSwiftApp 讀同一個 key 套用 preferredColorScheme。
    @AppStorage("appearanceMode") private var appearanceMode = "system"

    /// Muse 空間連結（在 Muse app 裡把空間分享成公開連結後貼進來）。
    @AppStorage("prepSpaceURL") private var prepSpaceURL = ""
    @AppStorage("scheduleSpaceURL") private var scheduleSpaceURL = ""
    @AppStorage("githubSpaceURL") private var githubSpaceURL = ""
    @AppStorage("festivalSpaceURL") private var festivalSpaceURL = ""
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    @State private var selectedSection = 0

    /// iPad（regular 寬度）用側邊欄排版，iPhone 用底部 Tab。
    private var isRegularWidth: Bool {
        #if os(iOS)
        return horizontalSizeClass == .regular
        #else
        return false
        #endif
    }

    /// 今日拆段（簡化版）：開關＋兩段自填文字，只影響今天顯示，不保存。
    @State private var splitEnabled = false
    @State private var splitFirstText = ""
    @State private var splitSecondText = ""

    @State private var calculusRemaining = 60 * 60
    @State private var linearAlgebraRemaining = 60 * 60

    /// 計時狀態提升到父層：現在跑哪一科、什麼時候結束。
    /// 用結束時間反推剩餘秒數，鎖屏或切 app 回來第一個 tick 就校正，
    /// 不會因為背景期間沒 tick 而少算。兩科同時只能跑一科。
    @State private var runningSubject: Subject?
    @State private var endDate: Date?

    /// 完成次數，當 sensoryFeedback 的觸發器；lastFinishedSubject 用來顯示換科提示。
    @State private var completionCount = 0
    @State private var lastFinishedSubject: Subject?

    /// 手動對調今日順序的覆寫開關，只影響今天這次開啟，不保存。
    @State private var orderSwapped = false
    /// 每秒更新的現在時間，給日期標題與開始倒數用。
    @State private var now = Date()
    /// 弱點清單（與備考頁共用同一份儲存），今日頁抽一張未解決的提醒。
    @AppStorage("weakPoints") private var weakPointsJSON = "[]"
    @State private var showingSettings = false
    @State private var showingFocus = false
    @State private var showingTodayAdjust = false
    /// 首次開啟引導，只出現一次。
    @AppStorage("hasOnboarded") private var hasOnboarded = false

    /// 科目顯示名稱設定（保守版科目可設定）：空字串 = 用預設名。
    /// 每日分鐘數牽動計時與紀錄語意，這版先固定各 60 分鐘。
    @AppStorage("calculusName") private var calculusNameSetting = ""
    @AppStorage("linearAlgebraName") private var linearAlgebraNameSetting = ""

    private var calculusName: String {
        let trimmed = calculusNameSetting.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "微積分" : trimmed
    }

    private var linearAlgebraName: String {
        let trimmed = linearAlgebraNameSetting.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "線性代數" : trimmed
    }

    /// 每科目前進度文字，存在偏好設定裡，關掉 app 還在。
    @AppStorage("calculusProgress") private var calculusProgress = ""
    @AppStorage("linearAlgebraProgress") private var linearAlgebraProgress = ""

    @AppStorage("studyRecords") private var recordsJSON = "{}"
    @State private var records: [String: StudyRecord] = [:]
    @State private var loaded = false

    /// 休息日日期字串（yyyy-MM-dd）陣列的 JSON，和讀書紀錄分開存，
    /// 不動 StudyRecord 結構，舊紀錄才不會解碼失敗。
    @AppStorage("restDays") private var restDaysJSON = "[]"
    @State private var restDaySet: Set<String> = []
    @State private var isRestDayToday = false

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var studiedSeconds: Int {
        2 * 60 * 60 - calculusRemaining - linearAlgebraRemaining
    }

    private var allDone: Bool {
        calculusRemaining == 0 && linearAlgebraRemaining == 0
    }

    /// 依日期決定今天哪科先（錨點 2026-12-21 微積分先，逐日對調），
    /// 純邏輯在 StudyLogic，有單元測試覆蓋。
    private var calculusFirstByDate: Bool {
        StudyLogic.calculusFirst(on: Date())
    }

    /// 實際顯示的順序：日期決定，再套用手動對調覆寫。
    private var calculusFirst: Bool {
        orderSwapped ? !calculusFirstByDate : calculusFirstByDate
    }

    private var orderText: String {
        calculusFirst
            ? "今日順序：\(calculusName) → \(linearAlgebraName)"
            : "今日順序：\(linearAlgebraName) → \(calculusName)"
    }

    // MARK: - 班表判定

    /// 今天在班表中的 index（週一起算，週一 = 0 … 週日 = 6）。
    private var todayScheduleIndex: Int {
        StudyLogic.scheduleIndex(for: Date())
    }

    /// 班表說今天是否打工。
    private var isWorkDayBySchedule: Bool {
        weeklySchedule.indices.contains(todayScheduleIndex)
            ? weeklySchedule[todayScheduleIndex]
            : false
    }

    /// 最終判定：覆寫優先，否則依班表。
    private var isWorkDay: Bool {
        switch workOverride {
        case 1: return false
        case 2: return true
        default: return isWorkDayBySchedule
        }
    }

    /// 時段來源小字，讓他知道今天為什麼是這個時間。
    private var scheduleSourceText: String {
        switch workOverride {
        case 1: return "手動指定：今天沒打工"
        case 2: return "手動指定：今天打工"
        default: return isWorkDayBySchedule ? "依班表：今天打工" : "依班表：今天沒打工"
        }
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
                           isToday: offset == 0,
                           isRestDay: restDaySet.contains(key))
        }
    }

    // MARK: - 計時控制

    private func remaining(for subject: Subject) -> Int {
        subject == .calculus ? calculusRemaining : linearAlgebraRemaining
    }

    private func setRemaining(_ value: Int, for subject: Subject) {
        let clamped = min(60 * 60, max(0, value))
        if subject == .calculus {
            calculusRemaining = clamped
        } else {
            linearAlgebraRemaining = clamped
        }
    }

    private func name(for subject: Subject) -> String {
        subject == .calculus ? calculusName : linearAlgebraName
    }

    private func notificationID(for subject: Subject) -> String {
        subject == .calculus ? "study-timer-calculus" : "study-timer-linear-algebra"
    }

    /// 把正在跑的那科剩餘秒數固定下來並停掉（暫停、或切換到另一科前用）。
    private func freezeRunning() {
        guard let subject = runningSubject, let end = endDate else { return }
        setRemaining(Int(end.timeIntervalSinceNow.rounded()), for: subject)
        NotificationManager.cancel(identifier: notificationID(for: subject))
        runningSubject = nil
        endDate = nil
    }

    private func start(_ subject: Subject) {
        if runningSubject != nil {
            freezeRunning()
        }
        var seconds = remaining(for: subject)
        if seconds == 0 {
            seconds = 60 * 60
            setRemaining(seconds, for: subject)
        }
        runningSubject = subject
        endDate = Date().addingTimeInterval(Double(seconds))
        lastFinishedSubject = nil
        NotificationManager.requestAuthorization()
        NotificationManager.schedule(subjectName: name(for: subject),
                                     seconds: seconds,
                                     identifier: notificationID(for: subject))
    }

    private func toggle(_ subject: Subject) {
        if runningSubject == subject {
            freezeRunning()
        } else {
            start(subject)
        }
    }

    private func reset(_ subject: Subject) {
        if runningSubject == subject {
            NotificationManager.cancel(identifier: notificationID(for: subject))
            runningSubject = nil
            endDate = nil
        }
        setRemaining(60 * 60, for: subject)
    }

    /// 手動補登／修正：delta 是剩餘秒數增減量，clamp 在 0...3600。
    /// 該科正在跑的話，結束時間和通知一起平移。
    private func adjust(_ subject: Subject, by delta: Int) {
        let newRemaining = min(60 * 60, max(0, remaining(for: subject) + delta))
        setRemaining(newRemaining, for: subject)
        guard runningSubject == subject else { return }
        if newRemaining == 0 {
            finish(subject)
        } else {
            endDate = Date().addingTimeInterval(Double(newRemaining))
            NotificationManager.schedule(subjectName: name(for: subject),
                                         seconds: newRemaining,
                                         identifier: notificationID(for: subject))
        }
    }

    /// 一科跑完（自然歸零或補登到歸零）：停計時、取消通知、震動、顯示換科提示。
    private func finish(_ subject: Subject) {
        NotificationManager.cancel(identifier: notificationID(for: subject))
        runningSubject = nil
        endDate = nil
        completionCount += 1
        lastFinishedSubject = subject
    }

    /// 每秒 tick：用結束時間重算剩餘秒數，歸零就完成。
    private func tick() {
        now = Date()
        guard let subject = runningSubject, let end = endDate else { return }
        let seconds = Int(end.timeIntervalSinceNow.rounded())
        if seconds <= 0 {
            setRemaining(0, for: subject)
            finish(subject)
        } else {
            setRemaining(seconds, for: subject)
        }
    }

    private var finishHintText: String? {
        guard let finished = lastFinishedSubject, !allDone else { return nil }
        let next = name(for: finished == .calculus ? .linearAlgebra : .calculus)
        return "\(name(for: finished))完成，換\(next)"
    }

    // MARK: - 紀錄保存

    private func loadRecords() {
        guard !loaded else { return }
        records = (try? JSONDecoder().decode([String: StudyRecord].self,
                                             from: Data(recordsJSON.utf8))) ?? [:]
        let restDays = (try? JSONDecoder().decode([String].self,
                                                  from: Data(restDaysJSON.utf8))) ?? []
        restDaySet = Set(restDays)
        isRestDayToday = restDaySet.contains(dateKey(for: Date()))
        let schedule = (try? JSONDecoder().decode([Bool].self,
                                                  from: Data(weeklyScheduleJSON.utf8))) ?? []
        // 長度不是 7 就補齊／截斷，舊資料或手改壞了也不會崩。
        weeklySchedule = Array((schedule + Array(repeating: false, count: 7)).prefix(7))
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

    private func saveRestDayToday() {
        guard loaded else { return }
        let key = dateKey(for: Date())
        if isRestDayToday {
            restDaySet.insert(key)
        } else {
            restDaySet.remove(key)
        }
        if let data = try? JSONEncoder().encode(Array(restDaySet).sorted()),
           let text = String(data: data, encoding: .utf8) {
            restDaysJSON = text
        }
    }

    /// 匯入備份合併：同日期兩科各取秒數較大值，休息日取聯集。
    /// 取較大值保證今天正在計時的進度不會被舊備份蓋掉；
    /// 若今天合併後已讀變多，剩餘秒數跟著縮短，計時中也同步平移結束時間與通知。
    private func applyImport(_ backup: BackupData) {
        guard loaded else { return }
        for (key, imported) in backup.records {
            if let existing = records[key] {
                records[key] = StudyRecord(
                    calculusSeconds: max(existing.calculusSeconds, imported.calculusSeconds),
                    linearAlgebraSeconds: max(existing.linearAlgebraSeconds,
                                              imported.linearAlgebraSeconds)
                )
            } else {
                records[key] = imported
            }
        }
        restDaySet.formUnion(backup.restDays)
        isRestDayToday = restDaySet.contains(dateKey(for: Date()))

        if let data = try? JSONEncoder().encode(records),
           let text = String(data: data, encoding: .utf8) {
            recordsJSON = text
        }
        if let data = try? JSONEncoder().encode(Array(restDaySet).sorted()),
           let text = String(data: data, encoding: .utf8) {
            restDaysJSON = text
        }

        // 今天的剩餘秒數對齊合併結果（只會變少或不變，不會倒退）。
        if let today = records[dateKey(for: Date())] {
            calculusRemaining = min(calculusRemaining,
                                    max(0, 60 * 60 - today.calculusSeconds))
            linearAlgebraRemaining = min(linearAlgebraRemaining,
                                         max(0, 60 * 60 - today.linearAlgebraSeconds))
        }
        if let subject = runningSubject {
            let seconds = remaining(for: subject)
            if seconds == 0 {
                finish(subject)
            } else {
                endDate = Date().addingTimeInterval(Double(seconds))
                NotificationManager.schedule(subjectName: name(for: subject),
                                             seconds: seconds,
                                             identifier: notificationID(for: subject))
            }
        }
    }

    /// 班表變更：存 JSON，並依目前提醒開關重新排程開始提醒。
    private func saveWeeklySchedule() {
        guard loaded else { return }
        if let data = try? JSONEncoder().encode(weeklySchedule),
           let text = String(data: data, encoding: .utf8) {
            weeklyScheduleJSON = text
        }
        NotificationManager.rescheduleStartReminders(enabled: startReminderEnabled,
                                                     weeklySchedule: weeklySchedule,
                                                     calculusName: calculusName,
                                                     linearAlgebraName: linearAlgebraName)
    }

    // MARK: - 畫面

    private var calculusCard: some View {
        SubjectCard(title: calculusName,
                    subtitle: "60 分鐘",
                    systemImage: "function",
                    progressPlaceholder: "目前進度，如 Stewart 11.8",
                    accent: .indigo,
                    remainingSeconds: calculusRemaining,
                    isRunning: runningSubject == .calculus,
                    progress: $calculusProgress,
                    onToggle: { toggle(.calculus) },
                    onReset: { reset(.calculus) },
                    onAdjust: { adjust(.calculus, by: $0) })
    }

    private var linearAlgebraCard: some View {
        SubjectCard(title: linearAlgebraName,
                    subtitle: "60 分鐘",
                    systemImage: "square.grid.3x3.fill",
                    progressPlaceholder: "目前進度，如 第 2 章 p.28",
                    accent: .orange,
                    remainingSeconds: linearAlgebraRemaining,
                    isRunning: runningSubject == .linearAlgebra,
                    progress: $linearAlgebraProgress,
                    onToggle: { toggle(.linearAlgebra) },
                    onReset: { reset(.linearAlgebra) },
                    onAdjust: { adjust(.linearAlgebra, by: $0) })
    }


    // MARK: - 今日頁大改版（日期、進度環、開始按鈕、倒數、里程碑、弱點抽卡）

    private var dateTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_TW")
        formatter.dateFormat = "M月d日 EEEE"
        return formatter.string(from: now)
    }

    /// 依今日順序，下一科該開始的（未讀滿的第一科）；都讀滿回 nil。
    private var nextSubject: Subject? {
        let ordered: [Subject] = calculusFirst ? [.calculus, .linearAlgebra]
                                               : [.linearAlgebra, .calculus]
        return ordered.first { remaining(for: $0) > 0 }
    }

    private var tonightStart: Date {
        let hour = isWorkDay ? 23 : 20
        return Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: now) ?? now
    }

    private var countdownText: String {
        if allDone { return "今日兩科都完成了" }
        if isRestDayToday { return "休息日，不計缺席" }
        if runningSubject != nil { return "專注進行中" }
        let diff = tonightStart.timeIntervalSince(now)
        if diff > 0 {
            let minutes = Int(diff) / 60
            return minutes >= 60
                ? "距離開始還有 \(minutes / 60) 小時 \(minutes % 60) 分"
                : "距離開始還有 \(minutes) 分鐘"
        }
        return "已到開始時間，點下面開始"
    }

    private var nextMilestoneText: String? {
        let milestones: [(String, String)] = [
            ("2027-02-01", "第一階段檢查點"), ("2027-07-01", "第二階段檢查點"),
            ("2027-09-01", "第三階段檢查點"), ("2028-02-01", "第四階段檢查點"),
            ("2028-07-01", "甄試／考試路線決定"), ("2028-09-01", "最後衝刺檢查點"),
        ]
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        for (dateText, title) in milestones {
            guard let date = formatter.date(from: dateText) else { continue }
            let days = Calendar.current.dateComponents([.day],
                from: Calendar.current.startOfDay(for: now),
                to: Calendar.current.startOfDay(for: date)).day ?? 0
            if days >= 0 { return "\(title) \(dateText)，還剩 \(days) 天" }
        }
        return nil
    }

    /// 今日弱點抽卡：未解決弱點中依日期輪替一張，每天換一張。
    private var dailyWeakPoint: WeakPoint? {
        let points = (try? JSONDecoder().decode([WeakPoint].self,
                                                from: Data(weakPointsJSON.utf8))) ?? []
        let open = points.filter { !$0.isResolved }
        guard !open.isEmpty else { return nil }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: now) ?? 0
        return open[day % open.count]
    }

    private func ring(fraction: Double, color: Color, size: CGFloat) -> some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: 14)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, fraction)))
                .stroke(color, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.6, dampingFraction: 0.85), value: fraction)
        }
        .frame(width: size, height: size)
    }


    // MARK: - 夜訊主題（夜空漸層＋星點；淺色是清晨版）

    private var nightBackground: some View {
        ZStack {
            LinearGradient(
                colors: colorScheme == .dark
                    ? [Color(red: 0.04, green: 0.06, blue: 0.16),
                       Color(red: 0.10, green: 0.13, blue: 0.32),
                       Color(red: 0.16, green: 0.12, blue: 0.30)]
                    : [Color(red: 0.93, green: 0.95, blue: 1.00),
                       Color(red: 0.98, green: 0.96, blue: 0.99),
                       Color(red: 1.00, green: 0.97, blue: 0.92)],
                startPoint: .top, endPoint: .bottom)
            if colorScheme == .dark {
                Canvas { context, size in
                    for i in 0..<80 {
                        let x = (sin(Double(i) * 12.9898) * 43758.5453)
                            .truncatingRemainder(dividingBy: 1)
                        let y = (sin(Double(i) * 78.233) * 12543.123)
                            .truncatingRemainder(dividingBy: 1)
                        let px = abs(x) * size.width
                        let py = abs(y) * size.height
                        let r = i % 5 == 0 ? 1.6 : 0.9
                        context.fill(
                            Path(ellipseIn: CGRect(x: px, y: py, width: r, height: r)),
                            with: .color(.white.opacity(i % 3 == 0 ? 0.55 : 0.28)))
                    }
                }
            }
        }
        .ignoresSafeArea()
    }

    // MARK: - 分頁

    /// 今日：打開第一眼，只放今天要做的事。
    private var todayTab: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(dateTitle)
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                    }
                    Spacer()
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.title3)
                    }
                    .accessibilityLabel("設定")
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // 進度環置中：外環第一科、內環第二科（依今日順序）。
                // 科目明細交給下方科目列，這裡只留總數與一句狀態。
                VStack(spacing: 10) {
                    ZStack {
                        ring(fraction: Double(3600 - remaining(for: calculusFirst ? .calculus : .linearAlgebra)) / 3600,
                             color: .indigo, size: isRegularWidth ? 208 : 168)
                        ring(fraction: Double(3600 - remaining(for: calculusFirst ? .linearAlgebra : .calculus)) / 3600,
                             color: .orange, size: isRegularWidth ? 156 : 124)
                        VStack(spacing: 0) {
                            Text("\(studiedSeconds / 60)")
                                .font(.system(size: 44, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .contentTransition(.numericText())
                                .animation(.spring(response: 0.5, dampingFraction: 0.9),
                                           value: studiedSeconds / 60)
                            Text("/ 120 分鐘")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text(countdownText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(splitEnabled
                         ? [splitFirstText, splitSecondText].filter { !$0.isEmpty }.joined(separator: " · ")
                         : (isWorkDay ? "今晚 23:00–01:00" : "今晚 20:00–22:00"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let milestone = nextMilestoneText {
                        Text(milestone)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("今日已讀 \(studiedSeconds / 60) 分鐘，共 120 分鐘。\(countdownText)")

                if let point = dailyWeakPoint {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("今日弱點複習 · \(point.subject)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(point.text)
                                .font(.subheadline)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 4)
                }

                if let hint = finishHintText, !allDone {
                    Label(hint, systemImage: "arrow.right.circle.fill")
                        .foregroundStyle(.green)
                        .font(.subheadline)
                }

                if calculusFirst {
                    calculusCard
                    linearAlgebraCard
                } else {
                    linearAlgebraCard
                    calculusCard
                }

                DisclosureGroup("今日調整", isExpanded: $showingTodayAdjust) {
                    VStack(alignment: .leading, spacing: 14) {
                    Picker("今天", selection: $workOverride) {
                        Text("依班表").tag(0)
                        Text("沒打工").tag(1)
                        Text("打工日").tag(2)
                    }
                    .pickerStyle(.segmented)

                    Text(scheduleSourceText)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 8) {
                        Toggle("今日拆段", isOn: $splitEnabled)
                        if splitEnabled {
                            TextField("第一段，如 21:50–22:50 高鐵上", text: $splitFirstText)
                                .textFieldStyle(.roundedBorder)
                                .autocorrectionDisabled()
                            TextField("第二段，如 00:00–01:00 回家後", text: $splitSecondText)
                                .textFieldStyle(.roundedBorder)
                                .autocorrectionDisabled()
                        }
                    }
                    .padding(.horizontal, 4)

                    Toggle("今日休息日", isOn: $isRestDayToday)
                        .padding(.horizontal, 4)


                    HStack {
                        Label(orderText, systemImage: "arrow.left.arrow.right")
                            .font(.subheadline)
                        Spacer()
                        Button("對調今日順序") {
                            orderSwapped.toggle()
                        }
                        .buttonStyle(.bordered)
                        .font(.subheadline)
                        .accessibilityLabel("對調今日順序，目前\(orderText)")
                    }
                    }
                    .padding(.top, 8)
                }
                .font(.subheadline)
                .padding(.horizontal, 4)

            }
            .padding(.horizontal, 20)
            .padding(.vertical)
        }
        .safeAreaInset(edge: .bottom) { todayBottomBar }
    }



    /// 今日頁底部固定主要動作：開始／進入專注，拇指好按。
    @ViewBuilder
    private var todayBottomBar: some View {
        if (nextSubject != nil && runningSubject == nil && !isRestDayToday)
            || runningSubject != nil {
            VStack(spacing: 0) {
                if let subject = nextSubject, runningSubject == nil, !isRestDayToday {
                    Button {
                        start(subject)
                        showingFocus = true
                    } label: {
                        Label("開始\(name(for: subject))", systemImage: "play.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(PressableProminentStyle())
                }

                if let running = runningSubject {
                    Button {
                        showingFocus = true
                    } label: {
                        Label("進入專注模式（\(name(for: running))計時中）",
                              systemImage: "moon.stars.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(PressableProminentStyle())
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 6)
            .background(.ultraThinMaterial)
        }
    }

    /// 分頁標題列：標題＋設定齒輪，各分頁一致。
    private func tabHeader(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 32, weight: .bold, design: .rounded))
            Spacer()
            Button {
                showingSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.title3)
            }
            .accessibilityLabel("設定")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 班表：每週設定一次，今晚時段自動判定。
    private var scheduleTab: some View {
        ScrollView {
            VStack(spacing: 14) {
                tabHeader("班表")
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        ForEach(0..<7, id: \.self) { index in
                            Button {
                                weeklySchedule[index].toggle()
                            } label: {
                                VStack(spacing: 4) {
                                    Text(["一", "二", "三", "四", "五", "六", "日"][index])
                                        .font(.headline)
                                    Text(weeklySchedule[index] ? "打工" : "休")
                                        .font(.caption2)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(weeklySchedule[index]
                                                ? Color.indigo.opacity(0.85)
                                                : Color.gray.opacity(0.15),
                                            in: RoundedRectangle(cornerRadius: 10))
                                .foregroundStyle(weeklySchedule[index] ? .white : .primary)
                                .overlay {
                                    if index == todayScheduleIndex {
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(Color.green, lineWidth: 2)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("週\(["一", "二", "三", "四", "五", "六", "日"][index])\(weeklySchedule[index] ? "打工" : "沒打工")，點按切換")
                        }
                    }
                    Text("點日期格切換，綠框是今天。打工日 23:00 讀，沒打工 20:00 讀")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Toggle("開始提醒通知", isOn: $startReminderEnabled)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

            }
            .padding()
        }
    }

    /// 統計：近 7 天、月曆熱力圖、備份。
    private var statsTab: some View {
        ScrollView {
            VStack(spacing: 14) {
                tabHeader("統計")
                VStack(alignment: .leading, spacing: 8) {
                    Chart(lastSevenDays) { day in
                        BarMark(x: .value("星期", day.label),
                                y: .value("分鐘", day.minutes))
                            .foregroundStyle(day.isRestDay ? Color.gray
                                             : day.isToday ? Color.green
                                             : Color.accentColor)
                    }
                    .chartYScale(domain: 0...120)
                    .frame(height: 160)
                }

                StatsView(records: records,
                          restDaySet: restDaySet,
                          calculusName: calculusName,
                          linearAlgebraName: linearAlgebraName,
                          onImport: applyImport)
            }
            .padding()
        }
    }

    /// 備考：弱點、考卷、里程碑。
    private var examTab: some View {
        ScrollView {
            VStack(spacing: 14) {
                tabHeader("備考")
            ExamView(calculusName: calculusName,
                     linearAlgebraName: linearAlgebraName,
                     calculusNameSetting: $calculusNameSetting,
                     linearAlgebraNameSetting: $linearAlgebraNameSetting)
            }
            .padding()
        }
    }

    /// 空間：Muse 空間連結＋外觀設定。
    private var spacesTab: some View {
        ScrollView {
            VStack(spacing: 14) {
                tabHeader("空間")
                VStack(alignment: .leading, spacing: 8) {
                    Text("貼上公開連結，之後一鍵開啟")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    SpaceLinkRow(title: "通訊研究所備考空間",
                                 systemImage: "graduationcap.fill",
                                 urlText: $prepSpaceURL)
                    SpaceLinkRow(title: "班表＋讀書時段儀表板",
                                 systemImage: "calendar.badge.clock",
                                 urlText: $scheduleSpaceURL)
                    SpaceLinkRow(title: "GitHub 開源收藏",
                                 systemImage: "star.fill",
                                 urlText: $githubSpaceURL)
                    SpaceLinkRow(title: "FestivalRadar",
                                 systemImage: "music.note.list",
                                 urlText: $festivalSpaceURL)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

            }
            .padding()
        }
    }


    /// 目前外觀模式對應的 ColorScheme，sheet 要自己套用，
    /// 否則切換時已開啟的 sheet 不會即時跟著變（要重開才生效）。
    private var currentColorScheme: ColorScheme? {
        switch appearanceMode {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    /// 設定：外觀、科目名稱、提醒、關於。從今日頁右上角齒輪開啟。
    private var settingsSheet: some View {
        NavigationStack {
            Form {
                Section("外觀") {
                    Picker("外觀模式", selection: $appearanceMode) {
                        Label("跟隨系統", systemImage: "circle.lefthalf.filled").tag("system")
                        Label("淺色", systemImage: "sun.max.fill").tag("light")
                        Label("深色", systemImage: "moon.fill").tag("dark")
                    }
                    .pickerStyle(.segmented)
                }
                Section("科目名稱") {
                    TextField("第一科，預設微積分", text: $calculusNameSetting)
                        .autocorrectionDisabled()
                    TextField("第二科，預設線性代數", text: $linearAlgebraNameSetting)
                        .autocorrectionDisabled()
                    Text("之後學機率、訊號與系統時，改名就能接著用")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section("提醒") {
                    Toggle("開始提醒通知", isOn: $startReminderEnabled)
                    Text("依班表在開始時間提醒（打工日 23:00、沒打工 20:00）")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section("關於") {
                    LabeledContent("每日目標", value: "2 小時（兩科各 60 分鐘）")
                    LabeledContent("目標", value: "中央大學通訊所")
                    LabeledContent("版本", value: "v2 每日使用版")
                }
            }
            .navigationTitle("設定")
            .preferredColorScheme(currentColorScheme)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { showingSettings = false }
                }
            }
        }
    }


    // MARK: - 專注模式

    /// 全螢幕專注：大字倒數＋進度環，只留暫停／繼續與離開。
    /// 離開不停止計時；一科完成時直接在裡面換下一科。
    private var focusCover: some View {
        let subject = runningSubject ?? nextSubject ?? (calculusFirst ? .calculus : .linearAlgebra)
        let remainingSeconds = remaining(for: subject)
        let finished = remainingSeconds == 0 && runningSubject == nil
        return FocusView(
            subjectName: name(for: subject),
            remainingSeconds: remainingSeconds,
            isRunning: runningSubject == subject,
            isFinished: finished,
            nextSubjectName: finished ? nextSubject.map { name(for: $0) } : nil,
            onToggle: { toggle(subject) },
            onStartNext: {
                if let next = nextSubject { start(next) }
            },
            onExit: { showingFocus = false }
        )
    }


    /// 首次開啟引導：三件事設定好，之後每天打開就能讀。
    private var onboardingSheet: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Label("夜訊", systemImage: "moon.stars.fill")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                Text("夜裡的訊號 · 每天 2 小時，往中央通訊所前進")
                    .foregroundStyle(.secondary)
            }
            Label("到「班表」分頁點日期格設定打工日，今晚時段自動判定",
                  systemImage: "calendar.badge.clock")
            Label("到「空間」分頁貼上 Muse 空間公開連結，之後一鍵開啟",
                  systemImage: "square.grid.2x2.fill")
            Label("在「班表」或設定開啟開始提醒，到時間通知你開讀",
                  systemImage: "bell.fill")
            Spacer()
            Button {
                hasOnboarded = true
            } label: {
                Text("開始使用")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .preferredColorScheme(currentColorScheme)
    }

    /// 五個分區的內容，iPhone Tab 與 iPad 側邊欄共用。
    @ViewBuilder
    private func sectionView(_ index: Int) -> some View {
        switch index {
        case 1: scheduleTab
        case 2: statsTab
        case 3: examTab
        case 4: spacesTab
        default: todayTab
        }
    }

    /// iPhone：底部五分頁。
    private var phoneTabView: some View {
        TabView {
            todayTab
                .background { nightBackground }
                .tabItem { Label("今日", systemImage: "sun.max.fill") }
            scheduleTab
                .background { nightBackground }
                .tabItem { Label("班表", systemImage: "calendar.badge.clock") }
            statsTab
                .background { nightBackground }
                .tabItem { Label("統計", systemImage: "chart.bar.fill") }
            examTab
                .background { nightBackground }
                .tabItem { Label("備考", systemImage: "graduationcap.fill") }
            spacesTab
                .background { nightBackground }
                .tabItem { Label("空間", systemImage: "square.grid.2x2.fill") }
        }
    }

    /// iPad 側邊欄一列：點按切換分區，選中時靛藍底。
    /// 不用 List(selection:)，那個 initializer 在 iOS 不可用。
    private func sidebarRow(_ index: Int, _ title: String, _ icon: String) -> some View {
        Button {
            selectedSection = index
        } label: {
            Label(title, systemImage: icon)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(selectedSection == index
                           ? Color.indigo.opacity(0.22) : Color.clear)
        .accessibilityAddTraits(selectedSection == index ? .isSelected : [])
    }

    /// iPad：左側邊欄選分區，右邊內容置中限寬。
    private var padSplitView: some View {
        NavigationSplitView {
            List {
                sidebarRow(0, "今日", "sun.max.fill")
                sidebarRow(1, "班表", "calendar.badge.clock")
                sidebarRow(2, "統計", "chart.bar.fill")
                sidebarRow(3, "備考", "graduationcap.fill")
                sidebarRow(4, "空間", "square.grid.2x2.fill")
            }
            .navigationTitle("夜訊")
        } detail: {
            sectionView(selectedSection)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
                .background { nightBackground }
        }
    }

    var body: some View {
        Group {
            if isRegularWidth {
                padSplitView
            } else {
                phoneTabView
            }
        }
        .sheet(isPresented: $showingSettings) { settingsSheet }
        .focusPresentation(isPresented: $showingFocus) { focusCover }
        .sheet(isPresented: Binding(get: { !hasOnboarded },
                                    set: { if !$0 { hasOnboarded = true } })) {
            onboardingSheet
        }
        .onAppear { loadRecords() }
        .onReceive(timer) { _ in tick() }
        .onChange(of: calculusRemaining) { _, _ in saveToday() }
        .onChange(of: linearAlgebraRemaining) { _, _ in saveToday() }
        .onChange(of: isRestDayToday) { _, _ in saveRestDayToday() }
        .onChange(of: weeklySchedule) { _, _ in saveWeeklySchedule() }
        .onChange(of: startReminderEnabled) { _, enabled in
            NotificationManager.rescheduleStartReminders(enabled: enabled,
                                                         weeklySchedule: weeklySchedule,
                                                         calculusName: calculusName,
                                                         linearAlgebraName: linearAlgebraName)
        }
        .onChange(of: calculusNameSetting) { _, _ in
            if startReminderEnabled { saveWeeklySchedule() }
        }
        .onChange(of: linearAlgebraNameSetting) { _, _ in
            if startReminderEnabled { saveWeeklySchedule() }
        }
        .sensoryFeedback(.success, trigger: completionCount)
        .sensoryFeedback(.impact(weight: .light), trigger: runningSubject == nil)
    }
}

/// 一列 Muse 空間連結：貼上公開連結後存進 AppStorage，之後每次打開都在；
/// 已設定時欄位收起顯示「已連結」，按「變更」才重新展開編輯。
private struct SpaceLinkRow: View {
    let title: String
    let systemImage: String
    @Binding var urlText: String
    @State private var editing = false
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    @State private var selectedSection = 0

    /// iPad（regular 寬度）用側邊欄排版，iPhone 用底部 Tab。
    private var isRegularWidth: Bool {
        #if os(iOS)
        return horizontalSizeClass == .regular
        #else
        return false
        #endif
    }

    private var trimmed: String {
        urlText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var url: URL? {
        guard let candidate = URL(string: trimmed),
              candidate.scheme == "https" || candidate.scheme == "http" else {
            return nil
        }
        return candidate
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(title, systemImage: systemImage)
                    .font(.subheadline)
                if url != nil && !editing {
                    Label("已連結", systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                }
                Spacer()
                Button("開啟") {
                    if let url { openURL(url) }
                }
                .buttonStyle(.bordered)
                .font(.subheadline)
                .disabled(url == nil)
                .accessibilityLabel("開啟\(title)")
            }
            if url == nil || editing {
                HStack(spacing: 8) {
                    TextField("貼上公開連結 https://…", text: $urlText)
                        .textFieldStyle(.roundedBorder)
                        .font(.caption)
                        .autocorrectionDisabled()
                        .noAutocapitalization()
                    if editing {
                        Button("完成") { editing = false }
                            .font(.caption)
                    }
                }
            } else {
                Button("變更連結") { editing = true }
                    .font(.caption)
            }
        }
    }
}

/// 專注模式畫面：深色底、大字倒數、進度環，手機放旁邊不分心。
/// 顯示期間螢幕常亮（iOS），離開時恢復系統自動鎖定。
private struct FocusView: View {
    let subjectName: String
    let remainingSeconds: Int
    let isRunning: Bool
    let isFinished: Bool
    let nextSubjectName: String?
    let onToggle: () -> Void
    let onStartNext: () -> Void
    let onExit: () -> Void

    private var timeText: String {
        String(format: "%02d:%02d", remainingSeconds / 60, remainingSeconds % 60)
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.03, green: 0.04, blue: 0.12),
                                    Color(red: 0.10, green: 0.12, blue: 0.30)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 28) {
                HStack {
                    Spacer()
                    Button {
                        onExit()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.gray)
                    }
                    .accessibilityLabel("離開專注模式，計時繼續")
                }

                Spacer()

                Label(subjectName, systemImage: "moon.stars.fill")
                    .font(.title3)
                    .foregroundStyle(.gray)

                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.12), lineWidth: 10)
                    Circle()
                        .trim(from: 0, to: max(0.001, Double(3600 - remainingSeconds) / 3600))
                        .stroke(Color.indigo,
                                style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 1), value: remainingSeconds)
                    Text(isFinished ? "完成" : timeText)
                        .font(.system(size: 64, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                }
                .frame(width: 260, height: 260)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(isFinished
                    ? "\(subjectName)完成"
                    : "\(subjectName)剩餘 \(remainingSeconds / 60) 分 \(remainingSeconds % 60) 秒")

                if isFinished, let next = nextSubjectName {
                    Button {
                        onStartNext()
                    } label: {
                        Label("開始\(next)", systemImage: "play.fill")
                            .font(.headline)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(PressableProminentStyle())
                } else if isFinished {
                    Label("今日兩科都完成了", systemImage: "checkmark.circle.fill")
                        .font(.headline)
                        .foregroundStyle(.green)
                    Button("回到今日頁") { onExit() }
                        .buttonStyle(.bordered)
                        .tint(.white)
                } else {
                    Button {
                        onToggle()
                    } label: {
                        Label(isRunning ? "暫停" : "繼續",
                              systemImage: isRunning ? "pause.fill" : "play.fill")
                            .font(.headline)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.bordered)
                    .tint(.white)
                    .controlSize(.large)
                }

                Spacer()
            }
            .padding()
        }
        .onAppear {
            #if os(iOS)
            UIApplication.shared.isIdleTimerDisabled = true
            #endif
        }
        .onDisappear {
            #if os(iOS)
            UIApplication.shared.isIdleTimerDisabled = false
            #endif
        }
    }
}

/// 專注模式呈現：iOS 全螢幕覆蓋；macOS（CI 建置）退回 sheet，
/// 因為 fullScreenCover 在 macOS 不存在。
private extension View {
    @ViewBuilder
    func focusPresentation<Content: View>(isPresented: Binding<Bool>,
                                          @ViewBuilder content: @escaping () -> Content) -> some View {
        #if os(iOS)
        self.fullScreenCover(isPresented: isPresented, content: content)
        #else
        self.sheet(isPresented: isPresented, content: content)
        #endif
    }
}

/// 主要按鈕：靛藍膠囊＋按壓縮放回饋。
struct PressableProminentStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .padding(.vertical, 14)
            .background(Color.indigo, in: RoundedRectangle(cornerRadius: 16))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7),
                       value: configuration.isPressed)
    }
}
