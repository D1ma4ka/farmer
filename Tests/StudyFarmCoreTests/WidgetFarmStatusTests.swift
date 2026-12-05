import Foundation
import XCTest
@testable import StudyFarmCore

final class WidgetFarmStatusTests: XCTestCase {
    func testStatusAndDeadlineFollowStartPauseResumeAndDiscard() throws {
        let date = Date(timeIntervalSince1970: 1_767_225_600)
        var clock = StudyClock()
        let calendar = Calendar(identifier: .gregorian)
        func snapshot(at offset: TimeInterval) -> WidgetFarmStatus {
            WidgetFarmStatus(farm: clock.farm, running: clock.running, now: date.addingTimeInterval(offset))
        }
        XCTAssertEqual(snapshot(at: 0), .empty)
        XCTAssertTrue(clock.prepareSession(crop: .wheat, topic: .graphs))
        clock.start(at: 0, date: date)
        let started = snapshot(at: 0)
        XCTAssertEqual(started, .growing(.wheat, deadline: date.addingTimeInterval(3600)))
        clock.advance(to: 60, date: date.addingTimeInterval(60), calendar: calendar)
        XCTAssertTrue(started.matches(snapshot(at: 60)))

        clock.pause(at: 1800, date: date.addingTimeInterval(1800), calendar: calendar)
        XCTAssertEqual(snapshot(at: 1800), .paused(.wheat, remaining: 1800))
        XCTAssertEqual(snapshot(at: 2500), .paused(.wheat, remaining: 1800))
        clock.start(at: 2500, date: date.addingTimeInterval(2500))
        let resumed = snapshot(at: 2500)
        let deadline = date.addingTimeInterval(4300)
        XCTAssertEqual(resumed, .growing(.wheat, deadline: deadline))
        XCTAssertEqual(resumed.at(deadline), .ready(.wheat))
        clock.pause(at: 3100, date: date.addingTimeInterval(3100), calendar: calendar)
        XCTAssertTrue(clock.discardPlant())
        XCTAssertEqual(snapshot(at: 3100), .empty)
    }

    func testWidgetStorageReplacesSnapshotsInSameProfile() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let storage = WidgetFarmStorage(profile: folder)
        addTeardownBlock { try FileManager.default.removeItem(at: folder) }
        XCTAssertThrowsError(try storage.load())
        let growing = WidgetFarmStatus.growing(.radish, deadline: Date(timeIntervalSince1970: 2250))
        try storage.save(growing)
        XCTAssertEqual(try storage.load(), growing)
        try storage.save(.paused(.radish, remaining: 150))
        XCTAssertEqual(try storage.load(), .paused(.radish, remaining: 150))
    }
}
