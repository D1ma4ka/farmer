import Foundation

public struct Preparation: Codable, Equatable {
    public struct Olympiad: Codable, Equatable {
        public let name: String
        public let date: Date

        public init(name: String, date: Date) {
            self.name = name
            self.date = date
        }

        public func daysLeft(from now: Date, calendar: Calendar) -> Int {
            calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
        }
    }

    public struct Goal: Codable, Equatable, Identifiable {
        public let id: UUID
        public let title: String
        public let weekOf: Date
        public fileprivate(set) var done: Bool
    }

    public struct Review: Codable, Equatable, Identifiable {
        public let id: UUID
        public fileprivate(set) var title: String
        public fileprivate(set) var topic: StudyTopic?
        public fileprivate(set) var dueOn: Date
        public fileprivate(set) var repetitions: Int

        public func isDue(on date: Date, calendar: Calendar) -> Bool {
            calendar.startOfDay(for: dueOn) <= calendar.startOfDay(for: date)
        }
    }

    public private(set) var olympiad: Olympiad?
    public private(set) var goals: [Goal] = []
    public private(set) var reviews: [Review] = []

    public init() {}

    public mutating func setOlympiad(name: String, date: Date) {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !title.isEmpty { olympiad = Olympiad(name: title, date: date) }
    }

    public mutating func addGoal(_ name: String, for date: Date, calendar: Calendar) {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, let week = calendar.dateInterval(of: .weekOfYear, for: date) else { return }
        // Keep a date inside its week so a time-zone move across midnight does not normally move the goal.
        let reference = week.start.addingTimeInterval((week.duration / 2))
        goals.append(Goal(id: UUID(), title: title, weekOf: reference, done: false))
    }

    public func goals(for date: Date, calendar: Calendar) -> [Goal] {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: date) else { return [] }
        return goals.filter { week.contains($0.weekOf) }
    }

    public mutating func toggleGoal(_ id: Goal.ID) {
        if let index = goals.firstIndex(where: { $0.id == id }) { goals[index].done.toggle() }
    }

    public mutating func removeGoal(_ id: Goal.ID) { goals.removeAll { $0.id == id } }

    public mutating func saveReview(id: Review.ID? = nil, title: String, topic: StudyTopic?, dueOn: Date) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        if let id {
            guard let index = reviews.firstIndex(where: { $0.id == id }) else { return }
            reviews[index].title = title
            reviews[index].topic = topic
            reviews[index].dueOn = dueOn
        } else {
            reviews.append(Review(id: UUID(), title: title, topic: topic, dueOn: dueOn, repetitions: 0))
        }
    }

    public mutating func repeatReview(_ id: Review.ID, on date: Date, calendar: Calendar) {
        guard let index = reviews.firstIndex(where: { $0.id == id }) else { return }
        let intervals = [1, 3, 7, 14, 30]
        let step = min(reviews[index].repetitions, intervals.count - 1)
        guard let next = calendar.date(byAdding: .day, value: intervals[step], to: calendar.startOfDay(for: date)) else { return }
        reviews[index].dueOn = next
        reviews[index].repetitions += 1
    }

    public mutating func removeReview(_ id: Review.ID) { reviews.removeAll { $0.id == id } }
}
