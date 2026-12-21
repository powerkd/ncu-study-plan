import XCTest
@testable import HelloSwift

final class StudyLogicTests: XCTestCase {

    /// 固定用台北時區的 Gregorian 日曆，測試結果不受執行機器時區影響。
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Taipei") ?? .current
        return calendar
    }

    private func date(year: Int, month: Int, day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    // MARK: - 順序逐日對調（錨點 2026-12-21 微積分先）

    func testAnchorDayCalculusFirst() throws {
        let anchor = try date(year: 2026, month: 12, day: 21)
        XCTAssertTrue(StudyLogic.calculusFirst(on: anchor, calendar: calendar))
    }

    func testDayAfterAnchorLinearAlgebraFirst() throws {
        let nextDay = try date(year: 2026, month: 12, day: 22)
        XCTAssertFalse(StudyLogic.calculusFirst(on: nextDay, calendar: calendar))
    }

    func testDayBeforeAnchorLinearAlgebraFirst() throws {
        let previousDay = try date(year: 2026, month: 12, day: 20)
        XCTAssertFalse(StudyLogic.calculusFirst(on: previousDay, calendar: calendar))
    }

    func testTwoDaysAfterAnchorCalculusFirstAgain() throws {
        let date = try date(year: 2026, month: 12, day: 23)
        XCTAssertTrue(StudyLogic.calculusFirst(on: date, calendar: calendar))
    }

    // MARK: - weekday 換算週一起算 index

    func testScheduleIndexForWeekday() {
        // Calendar weekday：1 = 週日 … 7 = 週六；班表 index：週一 = 0 … 週日 = 6
        XCTAssertEqual(StudyLogic.scheduleIndex(forWeekday: 2), 0) // 週一
        XCTAssertEqual(StudyLogic.scheduleIndex(forWeekday: 3), 1) // 週二
        XCTAssertEqual(StudyLogic.scheduleIndex(forWeekday: 4), 2) // 週三
        XCTAssertEqual(StudyLogic.scheduleIndex(forWeekday: 5), 3) // 週四
        XCTAssertEqual(StudyLogic.scheduleIndex(forWeekday: 6), 4) // 週五
        XCTAssertEqual(StudyLogic.scheduleIndex(forWeekday: 7), 5) // 週六
        XCTAssertEqual(StudyLogic.scheduleIndex(forWeekday: 1), 6) // 週日
    }

    func testScheduleIndexForDate() throws {
        // 2026-12-21 是週一、2026-12-27 是週日
        let monday = try date(year: 2026, month: 12, day: 21)
        XCTAssertEqual(StudyLogic.scheduleIndex(for: monday, calendar: calendar), 0)
        let sunday = try date(year: 2026, month: 12, day: 27)
        XCTAssertEqual(StudyLogic.scheduleIndex(for: sunday, calendar: calendar), 6)
    }

    // MARK: - 備份 JSON 編解碼

    func testBackupDataJSONRoundTrip() throws {
        let backup = BackupData(
            records: [
                "2026-12-21": StudyRecord(calculusSeconds: 3600, linearAlgebraSeconds: 1800),
                "2026-12-22": StudyRecord(calculusSeconds: 0, linearAlgebraSeconds: 3600)
            ],
            restDays: ["2026-12-25", "2026-12-26"]
        )
        let data = try JSONEncoder().encode(backup)
        let decoded = try JSONDecoder().decode(BackupData.self, from: data)

        XCTAssertEqual(decoded.records.count, 2)
        XCTAssertEqual(decoded.records["2026-12-21"]?.calculusSeconds, 3600)
        XCTAssertEqual(decoded.records["2026-12-21"]?.linearAlgebraSeconds, 1800)
        XCTAssertEqual(decoded.records["2026-12-22"]?.calculusSeconds, 0)
        XCTAssertEqual(decoded.records["2026-12-22"]?.linearAlgebraSeconds, 3600)
        XCTAssertEqual(decoded.restDays, ["2026-12-25", "2026-12-26"])
    }
}
