import Foundation
import UserNotifications

/// 本地通知：計時開始時排一個「時間到」通知，暫停或重設時取消。
/// 用系統排程的好處是 app 在背景或被凍結，時間到照樣會跳通知。
enum NotificationManager {

    /// 第一次開始計時時跟使用者要通知權限（之後呼叫不會再跳詢問）。
    static func requestAuthorization() {
        Task {
            _ = try? await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound])
        }
    }

    /// 排一個 seconds 秒後觸發的完成通知；同 identifier 的舊通知會先被移除。
    static func schedule(subjectName: String, seconds: Int, identifier: String) {
        let content = UNMutableNotificationContent()
        content.title = "讀書時間到"
        content.body = "\(subjectName) 60 分鐘完成，休息一下或換下一科"
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(1, Double(seconds)),
            repeats: false
        )
        let request = UNNotificationRequest(identifier: identifier,
                                            content: content,
                                            trigger: trigger)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.add(request, withCompletionHandler: nil)
    }

    /// 取消還沒觸發的通知（暫停、重設、手動補登到完成時用）。
    static func cancel(identifier: String) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    /// 開始提醒：每週固定時間提醒開始讀書，依班表決定每天幾點。
    /// weeklySchedule 長度 7、index 0 = 週一，true = 打工日（23:00 提醒），
    /// false = 沒打工（20:00 提醒）。enabled 為 false 時全部移除。
    /// 每次呼叫先清掉全部舊的 start-reminder-* 再重排，班表改了不會殘留。
    static func rescheduleStartReminders(enabled: Bool, weeklySchedule: [Bool],
                                         calculusName: String = "微積分",
                                         linearAlgebraName: String = "線性代數") {
        let center = UNUserNotificationCenter.current()
        // identifier 用 Calendar weekday（1 = 週日 … 7 = 週六）
        let identifiers = (1...7).map { "start-reminder-\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        guard enabled else { return }

        requestAuthorization()
        for (index, isWorkDay) in weeklySchedule.enumerated() {
            // index 0 = 週一（weekday 2）… index 5 = 週六（weekday 7）、index 6 = 週日（weekday 1）
            let weekday = index == 6 ? 1 : index + 2
            let content = UNMutableNotificationContent()
            content.title = "讀書時間到"
            content.body = isWorkDay
                ? "今晚 23:00–01:00，\(calculusName)＋\(linearAlgebraName)各 1 小時"
                : "今晚 20:00–22:00，\(calculusName)＋\(linearAlgebraName)各 1 小時"
            content.sound = .default

            var components = DateComponents()
            components.weekday = weekday
            components.hour = isWorkDay ? 23 : 20
            components.minute = 0
            let trigger = UNCalendarNotificationTrigger(dateMatching: components,
                                                        repeats: true)
            let request = UNNotificationRequest(
                identifier: "start-reminder-\(weekday)",
                content: content,
                trigger: trigger
            )
            center.add(request, withCompletionHandler: nil)
        }
    }
}
