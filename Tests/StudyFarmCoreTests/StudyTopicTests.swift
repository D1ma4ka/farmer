import Foundation
import XCTest
@testable import StudyFarmCore

final class StudyTopicTests: XCTestCase {
    private let date = Date(timeIntervalSince1970: 1_767_225_600)
    private let calendar = Calendar(identifier: .gregorian)

    func testTopicsAreUniqueAndIncludeTheThreePracticeChoices() {
        let topics = StudyTopic.Group.allCases.flatMap(\.topics)
        XCTAssertEqual(Set(topics).count, topics.count)
        XCTAssertEqual(StudyTopic.Group.practice.topics.map(\.title), [
            "Практика в муниципе", "Практика в регионе", "Задачки"
        ])
    }

    func testTopicChangesKeepPlantGrowthAndSplitHistory() {
        var clock = StudyClock()
        clock.selectTopic(.binarySearch)
        clock.start(at: 0, date: date)
        clock.selectTopic(.regionalPractice)
        XCTAssertEqual(clock.farm.selectedTopic, .binarySearch)
        clock.pause(at: 10, date: date.addingTimeInterval(10), calendar: calendar)
        clock.start(at: 20, date: date.addingTimeInterval(20))
        clock.pause(at: 25, date: date.addingTimeInterval(25), calendar: calendar)
        clock.selectTopic(.regionalPractice)
        XCTAssertEqual(clock.farm.plant(.radish).seconds, 15)
        XCTAssertEqual(clock.currentSessionSeconds, 0)
        clock.start(at: 30, date: date.addingTimeInterval(30))
        clock.pause(at: 50, date: date.addingTimeInterval(50), calendar: calendar)
        XCTAssertEqual(clock.farm.sessions.map(\.topic), [.binarySearch, .regionalPractice])
        XCTAssertEqual(clock.farm.timeByTopic, [.binarySearch: 15, .regionalPractice: 20])
        XCTAssertEqual(clock.farm.plant(.radish).seconds, 35)
    }

    func testOldSaveWithoutTopicsLoadsAndNewSelectionPersists() throws {
        var clock = StudyClock()
        clock.start(at: 0, date: date)
        clock.pause(at: 10, date: date.addingTimeInterval(10), calendar: calendar)
        let legacy = try JSONEncoder().encode(clock.farm)
        let json = try XCTUnwrap(String(data: legacy, encoding: .utf8))
        XCTAssertFalse(json.contains("selectedTopic"))
        XCTAssertFalse(json.contains("\"topic\""))
        let oldFarm = try JSONDecoder().decode(Farm.self, from: legacy)
        XCTAssertNil(oldFarm.selectedTopic)
        XCTAssertNil(oldFarm.sessions.first?.topic)

        clock = StudyClock(farm: oldFarm)
        clock.selectTopic(.problems)
        clock.start(at: 20, date: date.addingTimeInterval(20))
        clock.pause(at: 25, date: date.addingTimeInterval(25), calendar: calendar)
        let restored = try JSONDecoder().decode(Farm.self, from: JSONEncoder().encode(clock.farm))
        XCTAssertEqual(restored.selectedTopic, .problems)
        XCTAssertEqual(restored.sessions.map(\.topic), [nil, .problems])
        XCTAssertEqual(restored.timeByTopic, [.problems: 5])
        XCTAssertEqual(restored.total, 15)
    }
}
