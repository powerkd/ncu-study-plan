import Foundation

/// 兩科的識別，計時狀態用它表示「現在跑的是哪一科」。
enum Subject {
    case calculus
    case linearAlgebra
}

/// 一天的讀書紀錄：兩科各讀了幾秒。
/// Codable 讓它能轉成 JSON 存進 @AppStorage，也能轉回來。
/// 注意：不要改這個結構的欄位，舊版存的 JSON 會解碼失敗；新資料另外存。
struct StudyRecord: Codable {
    var calculusSeconds: Int
    var linearAlgebraSeconds: Int
}

/// 匯出／匯入備份的格式：全部讀書紀錄＋休息日日期，一包 JSON。
/// 匯入時與現有資料合併（同日期取秒數較大值、休息日取聯集），不整包覆蓋。
struct BackupData: Codable {
    var records: [String: StudyRecord]
    var restDays: [String]
}

/// 近 7 天長條圖的一根柱子。
struct DayStat: Identifiable {
    let id: String      // 日期字串，如 "2026-12-21"
    let label: String   // 星期，如 "一"
    let minutes: Int    // 當天總分鐘數
    let isToday: Bool
    let isRestDay: Bool // 休息日柱子用灰色，和「沒讀」區分
}
