import Foundation

/// 純邏輯函式：不讀全域狀態，日期與 Calendar 都由參數傳入，
/// 方便單元測試固定輸入驗證輸出。ContentView 只負責呼叫與顯示。
enum StudyLogic {

    /// 依日期決定今天哪科先：以 2026-12-21（微積分先）為錨點，
    /// 相差偶數天微積分先，奇數天線性代數先，逐日對調。
    /// 錨點之前的日期相差天數為負數，負奇數 % 2 == -1，一樣判為線代先。
    static func calculusFirst(on date: Date, calendar: Calendar = .current) -> Bool {
        let anchor = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21)) ?? date
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: anchor),
            to: calendar.startOfDay(for: date)
        ).day ?? 0
        return days % 2 == 0
    }

    /// Calendar weekday（1 = 週日 … 7 = 週六）換算成週一起算的班表 index
    /// （週一 = 0 … 週日 = 6）。
    static func scheduleIndex(forWeekday weekday: Int) -> Int {
        (weekday + 5) % 7
    }

    /// 某日期在班表中的 index（週一起算）。
    static func scheduleIndex(for date: Date, calendar: Calendar = .current) -> Int {
        scheduleIndex(forWeekday: calendar.component(.weekday, from: date))
    }
}
