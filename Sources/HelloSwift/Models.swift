import Foundation

/// 一天的讀書紀錄：兩科各讀了幾秒。
/// Codable 讓它能轉成 JSON 存進 @AppStorage，也能轉回來。
struct StudyRecord: Codable {
    var calculusSeconds: Int
    var linearAlgebraSeconds: Int
}

/// 近 7 天長條圖的一根柱子。
struct DayStat: Identifiable {
    let id: String      // 日期字串，如 "2026-12-21"
    let label: String   // 星期，如 "一"
    let minutes: Int    // 當天總分鐘數
    let isToday: Bool
}
