import Foundation
import XCTest
@testable import StudyFarmCore

final class StudyFarmTests: XCTestCase {
    private let epoch = Date(timeIntervalSince1970: 1_767_225_600)
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        return calendar
    }

    func testDurationsAndGrowthThresholds() {
        let target: [TimeInterval] = [1500, 3600, 7200, 10_800, 18_000, 28_800, 43_200, 90_000]
        XCTAssertEqual(Crop.allCases.map(\.requiredSeconds), target)
        for crop in Crop.allCases {
            for stage in 0...5 {
                XCTAssertEqual(crop.stage(at: crop.requiredSeconds * Double(stage) / 5), stage)
            }
            XCTAssertEqual(crop.stage(at: crop.requiredSeconds - 1), 4)
            XCTAssertEqual(crop.stage(at: -1), 0)
        }
    }

    func testPauseAndResumeDoNotCreditPausedIntervalOrDuplicateSamples() {
        var clock = StudyClock()
        clock.start(at: 10, date: epoch)
        clock.start(at: 30, date: epoch.addingTimeInterval(20))
        clock.advance(to: 35, date: epoch.addingTimeInterval(25), calendar: calendar)
        clock.advance(to: 35, date: epoch.addingTimeInterval(25), calendar: calendar)
        clock.pause(at: 80, date: epoch.addingTimeInterval(70), calendar: calendar)
        clock.pause(at: 500, date: epoch.addingTimeInterval(490), calendar: calendar)
        clock.start(at: 500, date: epoch.addingTimeInterval(490))
        clock.pause(at: 540, date: epoch.addingTimeInterval(530), calendar: calendar)
        XCTAssertEqual(clock.farm.plant(.radish).seconds, 110)
        XCTAssertEqual(clock.farm.sessions.count, 1)
        XCTAssertEqual(clock.currentSessionSeconds, 110)
        XCTAssertFalse(clock.running)
    }

    func testSleepPauseDoesNotCreditOvernightAndResumeRequiresStart() {
        var clock = StudyClock()
        clock.start(at: 0, date: epoch)
        clock.pause(at: 18.5, date: epoch.addingTimeInterval(18.5), calendar: calendar)
        let wake = epoch.addingTimeInterval(86_400)
        clock.advance(to: 86_400, date: wake, calendar: calendar)
        XCTAssertEqual(clock.farm.total, 18.5)
        XCTAssertFalse(clock.running)
        clock.start(at: 86_401, date: wake.addingTimeInterval(1))
        clock.advance(to: 86_403, date: wake.addingTimeInterval(3), calendar: calendar)
        XCTAssertEqual(clock.farm.total, 20.5)
        XCTAssertEqual(clock.farm.studyTime(.day, now: wake, calendar: calendar), 2)
        XCTAssertEqual(clock.farm.longestStreak(calendar: calendar), 2)
    }

    func testCalendarSplitsMidnightAndUsesWeekAndMonthBoundaries() throws {
        let sunday = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 5, day: 31, hour: 23, minute: 59, second: 50)))
        let monday = sunday.addingTimeInterval(21)
        var clock = StudyClock()
        clock.start(at: 123, date: sunday)
        clock.pause(at: 144, date: monday, calendar: calendar)
        XCTAssertEqual(clock.farm.studyTime(.day, now: sunday, calendar: calendar), 10)
        XCTAssertEqual(clock.farm.studyTime(.day, now: monday, calendar: calendar), 11)
        XCTAssertEqual(clock.farm.studyTime(.weekOfYear, now: monday, calendar: calendar), 11)
        XCTAssertEqual(clock.farm.studyTime(.month, now: monday, calendar: calendar), 11)
        XCTAssertEqual(clock.farm.longestStreak(calendar: calendar), 2)
        clock.start(at: 200, date: monday.addingTimeInterval(3 * 86_400))
        clock.pause(at: 204, date: monday.addingTimeInterval(3 * 86_400 + 4), calendar: calendar)
        XCTAssertEqual(clock.farm.longestStreak(calendar: calendar), 2)
    }

    func testWallClockChangeDoesNotCreditExtraTime() {
        var clock = StudyClock()
        clock.start(at: 10, date: epoch)
        clock.advance(to: 15, date: epoch.addingTimeInterval(-3600), calendar: calendar)
        clock.pause(at: 19, date: epoch.addingTimeInterval(3600), calendar: calendar)
        XCTAssertEqual(clock.farm.total, 9)
        XCTAssertEqual(clock.farm.sessions.first?.days.values.reduce(0, +), 9)
    }

    func testRoundTripRestartWithRunningCheckpoint() throws {
        let storage = try temporaryStorage()
        XCTAssertEqual(try storage.load(), Farm())
        var clock = StudyClock()
        clock.start(at: 0, date: epoch)
        clock.advance(to: 123.5, date: epoch.addingTimeInterval(123.5), calendar: calendar)
        try storage.save(clock.farm)

        var restoredClock = StudyClock(farm: try storage.load())
        XCTAssertFalse(restoredClock.running)
        restoredClock.advance(to: 30_000, date: epoch.addingTimeInterval(30_000), calendar: calendar)
        XCTAssertEqual(restoredClock.farm.plant(.radish).seconds, 123.5)
        restoredClock.start(at: 30_001, date: epoch.addingTimeInterval(30_001))
        restoredClock.pause(at: 30_002, date: epoch.addingTimeInterval(30_002), calendar: calendar)
        XCTAssertEqual(restoredClock.farm.total, 124.5)
        XCTAssertEqual(restoredClock.farm.sessions.count, 2)
        try storage.save(restoredClock.farm)
        XCTAssertEqual(try storage.load(), restoredClock.farm)
    }

    func testInvalidSaveIsReportedWithoutOverwritingIt() throws {
        let storage = try temporaryStorage()
        try storage.save(Farm())
        let badData = Data("invalid json".utf8)
        try badData.write(to: storage.file, options: .atomic)
        XCTAssertThrowsError(try storage.load())
        XCTAssertEqual(try Data(contentsOf: storage.file), badData)
    }

    func testCropRemainsLockedAfterPauseAndRestartUntilDiscarded() throws {
        let storage = try temporaryStorage()
        var clock = StudyClock()
        XCTAssertTrue(clock.prepareSession(crop: .wheat, topic: .graphs))
        clock.start(at: 0, date: epoch)
        XCTAssertTrue(clock.farm.isCultivating)
        XCTAssertFalse(clock.discardPlant())
        clock.pause(at: 1800, date: epoch.addingTimeInterval(1800), calendar: calendar)
        clock.finishSession()
        clock.select(.potato)
        XCTAssertEqual(clock.farm.selected, .wheat)
        XCTAssertFalse(clock.prepareSession(crop: .potato, topic: .problems))

        try storage.save(clock.farm)
        clock = StudyClock(farm: try storage.load())
        XCTAssertFalse(clock.running)
        XCTAssertFalse(clock.prepareSession(crop: .potato, topic: .problems))
        XCTAssertEqual(clock.farm.plant(.wheat).seconds, 1800)
        XCTAssertTrue(clock.discardPlant())
        XCTAssertEqual(clock.farm.plant(.wheat).seconds, 0)
        XCTAssertEqual(clock.farm.timeByTopic, [.graphs: 1800])
        XCTAssertFalse(clock.farm.isCultivating)
        XCTAssertTrue(clock.prepareSession(crop: .potato, topic: .problems))
        XCTAssertEqual(clock.farm.selected, .potato)
    }

    func testLegacyPausedCropIsLockedEvenWithoutCultivationFlag() throws {
        var clock = StudyClock()
        clock.start(at: 0, date: epoch)
        clock.pause(at: 10, date: epoch.addingTimeInterval(10), calendar: calendar)
        let encoded = try JSONEncoder().encode(clock.farm)
        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        legacy.removeValue(forKey: "cultivationStarted")
        clock = StudyClock(farm: try JSONDecoder().decode(Farm.self, from: JSONSerialization.data(withJSONObject: legacy)))
        XCTAssertTrue(clock.farm.isCultivating)
        XCTAssertFalse(clock.prepareSession(crop: .tomato, topic: nil))
    }

    func testMaturityCapsTimeAndHarvestCannotBeCountedTwiceEvenAfterRestart() throws {
        let storage = try temporaryStorage()
        var clock = StudyClock()
        XCTAssertNil(clock.harvest())
        clock.start(at: 0, date: epoch)
        XCTAssertEqual(clock.advance(to: 1750, date: epoch.addingTimeInterval(1750), calendar: calendar), .radish)
        XCTAssertFalse(clock.running)
        XCTAssertEqual(clock.farm.total, 1500)
        XCTAssertNil(clock.advance(to: 2000, date: epoch.addingTimeInterval(2000), calendar: calendar))
        try storage.save(clock.farm)
        clock = StudyClock(farm: try storage.load())
        clock.start(at: 2000, date: epoch.addingTimeInterval(2000))
        XCTAssertFalse(clock.running)
        XCTAssertEqual(clock.harvest(), .radish)
        try storage.save(clock.farm)
        clock = StudyClock(farm: try storage.load())
        XCTAssertNil(clock.harvest())
        XCTAssertEqual(clock.farm.plant(.radish).harvested, 1)
        XCTAssertEqual(clock.farm.plant(.radish).seconds, 0)
        XCTAssertEqual(clock.farm.total, 1500)
    }

    func testDevelopmentRateCanGrowLongestCropIn25Seconds() {
        var clock = StudyClock()
        clock.select(.pumpkin)
        clock.start(at: 0, date: epoch)
        XCTAssertNil(clock.advance(to: 24, date: epoch.addingTimeInterval(24), calendar: calendar, rate: 3600))
        XCTAssertEqual(clock.advance(to: 25, date: epoch.addingTimeInterval(25), calendar: calendar, rate: 3600), .pumpkin)
        XCTAssertEqual(clock.farm.total, 90_000)
        XCTAssertEqual(clock.farm.studyTime(.day, now: epoch, calendar: calendar), 90_000)
    }

    func testOriginalArtHasDistinctStagesPalettesAndActionFrames() {
        for crop in Crop.allCases {
            let stages = (0...5).map { PixelArt.plant(crop, stage: $0).rgba }
            XCTAssertEqual(Set(stages).count, 6, crop.name)
        }
        for stage in 0...5 {
            let crops = Crop.allCases.map { PixelArt.plant($0, stage: stage).rgba }
            XCTAssertEqual(Set(crops).count, 8, "Stage \(stage)")
        }
        let day = PixelArt.farm(night: false)
        XCTAssertEqual(day.rgba.count, day.width * day.height * 4)
        XCTAssertNotEqual(day.rgba, PixelArt.farm(night: true).rgba)
        for action in [PixelArt.FarmWork.walk, .till, .water, .harvest] {
            let frames = (0...3).map { PixelArt.farmer(work: action, frame: $0, night: false).rgba }
            XCTAssertGreaterThan(Set(frames).count, 1)
        }
    }

    private func temporaryStorage() throws -> FarmStorage {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("StudyFarm-\(UUID())", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        addTeardownBlock { try FileManager.default.removeItem(at: folder) }
        return FarmStorage(file: folder.appendingPathComponent("farm.json"))
    }
}
