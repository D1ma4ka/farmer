import Foundation
import XCTest
@testable import StudyFarmCore

final class MotivationTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    func testAchievementProgressAndUnlockFromExistingFarmData() {
        let day = Date(timeIntervalSince1970: 1_767_225_600)
        var clock = StudyClock()
        let empty = AchievementProgress(farm: clock.farm, calendar: calendar)
        XCTAssertTrue(Achievement.allCases.allSatisfy { !empty.unlocked($0) })

        clock.start(at: 0, date: day)
        clock.pause(at: 30, date: day.addingTimeInterval(30), calendar: calendar)
        XCTAssertEqual(AchievementProgress(farm: clock.farm, calendar: calendar).fraction(.start), 0.5)

        for crop in Crop.allCases {
            clock.select(crop)
            clock.start(at: 50, date: day)
            clock.advance(to: 50 + crop.requiredSeconds, date: day, calendar: calendar)
            XCTAssertEqual(clock.harvest(), crop)
        }
        let complete = AchievementProgress(farm: clock.farm, calendar: calendar)
        for achievement in [Achievement.start, .hour, .tenHours, .firstHarvest, .fiveHarvests, .allCrops] {
            XCTAssertTrue(complete.unlocked(achievement))
        }
    }

    func testStreakAwardsUseConsecutiveStudyDays() {
        var clock = StudyClock()
        for day in 1...7 {
            let date = Date(timeIntervalSince1970: 86_400 * Double(day))
            clock.start(at: 0, date: date)
            clock.pause(at: 1, date: date.addingTimeInterval(1), calendar: calendar)
            let progress = AchievementProgress(farm: clock.farm, calendar: calendar)
            XCTAssertEqual(progress.unlocked(.threeDays), day >= 3)
            XCTAssertEqual(progress.unlocked(.sevenDays), day == 7)
        }
    }

    func testDailyEncouragementUsesLocalDayAndVariesWithoutEarlyRepeats() throws {
        XCTAssertGreaterThanOrEqual(Encouragement.phrases.count, 30)
        XCTAssertTrue(Encouragement.phrases.contains("D1ma4ka, у тебя все получится!"))
        let start = Date(timeIntervalSince1970: -86_400)
        let phrases = try (0..<Encouragement.phrases.count).map { offset in
            let day = try XCTUnwrap(calendar.date(byAdding: .day, value: offset, to: start))
            let phrase = Encouragement.daily(at: day, calendar: calendar)
            XCTAssertEqual(phrase, Encouragement.daily(at: day.addingTimeInterval(123), calendar: calendar))
            return phrase
        }
        XCTAssertEqual(Set(phrases).count, Encouragement.phrases.count)
    }
}
