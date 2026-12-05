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

    func testPreparingNewSessionKeepsGrowthAndCreatesSeparateHistoryWithSameChoices() throws {
        var clock = StudyClock()
        XCTAssertTrue(clock.prepareSession(crop: .wheat, topic: .graphs))
        clock.start(at: 0, date: date)
        XCTAssertFalse(clock.prepareSession(crop: .radish, topic: .problems))
        clock.pause(at: 60, date: date.addingTimeInterval(60), calendar: calendar)

        XCTAssertTrue(clock.prepareSession(crop: .wheat, topic: .graphs))
        XCTAssertEqual(clock.farm.plant(.wheat).seconds, 60)
        let data = try JSONEncoder().encode(clock.farm)
        clock = StudyClock(farm: try JSONDecoder().decode(Farm.self, from: data))
        XCTAssertEqual(clock.farm.selected, .wheat)
        XCTAssertEqual(clock.farm.selectedTopic, .graphs)
        clock.start(at: 70, date: date.addingTimeInterval(70))
        clock.pause(at: 100, date: date.addingTimeInterval(100), calendar: calendar)
        XCTAssertEqual(clock.farm.sessions.map(\.topic), [.graphs, .graphs])
        XCTAssertEqual(clock.farm.sessions.map(\.seconds), [60, 30])
        XCTAssertEqual(clock.farm.plant(.wheat).seconds, 90)
    }

    func testRipePlantCannotStartAndLeavesOriginalChoicesIntact() {
        var clock = StudyClock()
        clock.start(at: 0, date: date)
        clock.advance(to: Crop.radish.requiredSeconds, date: date, calendar: calendar)
        let farm = clock.farm
        XCTAssertFalse(clock.prepareSession(crop: .radish, topic: .problems))
        XCTAssertFalse(clock.prepareSession(crop: .wheat, topic: .municipalPractice))
        XCTAssertEqual(clock.farm, farm)
        XCTAssertEqual(clock.harvest(), .radish)
        XCTAssertTrue(clock.prepareSession(crop: .wheat, topic: .municipalPractice))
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
