import Foundation
import XCTest
@testable import StudyFarmCore

final class PreparationTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = TimeZone(identifier: "Europe/Moscow")!
        return calendar
    }

    func testOlympiadCountdownAndWeeklyGoalsSurviveSave() throws {
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 7)))
        let next = try XCTUnwrap(calendar.date(byAdding: .weekOfYear, value: 1, to: start))
        var plan = Preparation()
        plan.setOlympiad(name: "  Региональный этап  ", date: next)
        plan.addGoal("Два пробных тура", for: start, calendar: calendar)
        plan.addGoal("Повторить графы", for: next, calendar: calendar)
        plan.addGoal("  ", for: next, calendar: calendar)
        let goalID = try XCTUnwrap(plan.goals(for: start, calendar: calendar).first?.id)
        plan.toggleGoal(goalID)
        let restored = try JSONDecoder().decode(Preparation.self, from: JSONEncoder().encode(plan))
        XCTAssertEqual(restored.olympiad?.name, "Региональный этап")
        XCTAssertEqual(restored.olympiad?.daysLeft(from: start, calendar: calendar), 7)
        XCTAssertEqual(restored.goals(for: start, calendar: calendar).map(\.done), [true])
        XCTAssertEqual(restored.goals(for: next, calendar: calendar).map(\.title), ["Повторить графы"])
        XCTAssertTrue(restored.reviews.isEmpty)
    }

    func testReviewIntervalsAndEditingPreserveTopicAndRepetitions() throws {
        let today = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 21)))
        var plan = Preparation()
        plan.saveReview(title: "Границы в бинпоиске", topic: .binarySearch, dueOn: today)
        let review = try XCTUnwrap(plan.reviews.first)
        XCTAssertTrue(review.isDue(on: today, calendar: calendar))
        plan.repeatReview(review.id, on: today, calendar: calendar)
        let first = try XCTUnwrap(plan.reviews.first)
        XCTAssertFalse(first.isDue(on: today, calendar: calendar))
        XCTAssertEqual(calendar.dateComponents([.day], from: calendar.startOfDay(for: today), to: first.dueOn).day, 1)

        plan.saveReview(id: review.id, title: "Бинарный поиск без подсказки", topic: .binarySearch, dueOn: first.dueOn)
        plan.repeatReview(review.id, on: first.dueOn, calendar: calendar)
        let second = try XCTUnwrap(plan.reviews.first)
        XCTAssertEqual(second.topic, .binarySearch)
        XCTAssertEqual(second.repetitions, 2)
        XCTAssertEqual(calendar.dateComponents([.day], from: first.dueOn, to: second.dueOn).day, 3)
        let restored = try JSONDecoder().decode(Preparation.self, from: JSONEncoder().encode(plan))
        XCTAssertEqual(restored.reviews, [second])
        plan.removeReview(review.id)
        XCTAssertTrue(plan.reviews.isEmpty)
    }
}
