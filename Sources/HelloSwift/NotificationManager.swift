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
}
