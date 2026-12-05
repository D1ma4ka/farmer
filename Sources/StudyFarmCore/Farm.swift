import Foundation

public enum Crop: String, CaseIterable, Codable, Hashable {
    case radish, wheat, potato, tomato, carrot, corn, watermelon, pumpkin

    public var name: String {
        switch self {
        case .radish: return "Редис"
        case .wheat: return "Пшеница"
        case .potato: return "Картофель"
        case .tomato: return "Помидор"
        case .carrot: return "Морковь"
        case .corn: return "Кукуруза"
        case .watermelon: return "Арбуз"
        case .pumpkin: return "Золотая тыква"
        }
    }

    public var requiredSeconds: TimeInterval {
        switch self {
        case .radish: return 25 * 60
        case .wheat: return 60 * 60
        case .potato: return 2 * 3600
        case .tomato: return 3 * 3600
        case .carrot: return 5 * 3600
        case .corn: return 8 * 3600
        case .watermelon: return 12 * 3600
        case .pumpkin: return 25 * 3600
        }
    }

    public func stage(at seconds: TimeInterval) -> Int {
        let fraction = max(0, min(seconds / requiredSeconds, 1))
        return Int(fraction * 5)
    }
}

public struct Plant: Codable, Equatable {
    public var seconds: TimeInterval = 0
    public var harvested = 0

    public init() {}
}

public struct StudySession: Identifiable, Codable, Equatable {
    public let id: UUID
    public let crop: Crop
    public let startedAt: Date
    public let topic: StudyTopic?
    public fileprivate(set) var seconds: TimeInterval = 0
    public fileprivate(set) var days: [Date: TimeInterval] = [:]
}

public struct Farm: Codable, Equatable {
    public fileprivate(set) var selected: Crop = .radish
    public fileprivate(set) var selectedTopic: StudyTopic?
    public fileprivate(set) var cultivationStarted: Bool?
    public fileprivate(set) var plants: [Crop: Plant] = [:]
    public fileprivate(set) var sessions: [StudySession] = []

    public init() {}

    public func plant(_ crop: Crop) -> Plant {
        plants[crop, default: Plant()]
    }

    public var isCultivating: Bool { cultivationStarted == true || plant(selected).seconds > 0 }

    public var ready: Bool { plant(selected).seconds >= selected.requiredSeconds }

    public var total: TimeInterval { sessions.reduce(0) { $0 + $1.seconds } }

    public func studyTime(_ component: Calendar.Component, now: Date, calendar: Calendar) -> TimeInterval {
        guard let interval = calendar.dateInterval(of: component, for: now) else { return 0 }
        return sessions.reduce(0) { total, session in
            total + session.days.reduce(0) { subtotal, entry in
                subtotal + (entry.key >= interval.start && entry.key < interval.end ? entry.value : 0)
            }
        }
    }

    public var timeByTopic: [StudyTopic: TimeInterval] {
        sessions.reduce(into: [:]) { totals, session in
            if let topic = session.topic { totals[topic, default: 0] += session.seconds }
        }
    }

    public func longestStreak(calendar: Calendar) -> Int {
        var daily: [Date: TimeInterval] = [:]
        for session in sessions {
            for (day, seconds) in session.days {
                daily[calendar.startOfDay(for: day), default: 0] += seconds
            }
        }
        var previous: Date?
        var streak = 0
        var record = 0
        for day in daily.keys.sorted() where daily[day, default: 0] >= 1 {
            let nextDay = previous.flatMap { calendar.date(byAdding: .day, value: 1, to: $0) }
            streak = nextDay == day ? streak + 1 : 1
            record = max(record, streak)
            previous = day
        }
        return record
    }
}

public struct StudyClock {
    private struct Anchor {
        var uptime: TimeInterval
        var date: Date
    }

    public private(set) var farm: Farm
    private var anchor: Anchor?
    private var sessionID: UUID?
    private var sessionStart: Date?
    public var running: Bool { anchor != nil }
    public var currentSessionSeconds: TimeInterval {
        guard let last = farm.sessions.last, last.id == sessionID else { return 0 }
        return last.seconds
    }

    public init(farm: Farm = Farm()) { self.farm = farm }

    public mutating func select(_ crop: Crop) {
        guard !running, !farm.isCultivating, farm.selected != crop else { return }
        farm.selected = crop
        finishSession()
    }

    public mutating func selectTopic(_ topic: StudyTopic?) {
        guard !running, farm.selectedTopic != topic else { return }
        farm.selectedTopic = topic
        finishSession()
    }

    /// Replaces the paused session only after both choices are confirmed.
    @discardableResult
    public mutating func prepareSession(crop: Crop, topic: StudyTopic?) -> Bool {
        guard !running, !farm.isCultivating || crop == farm.selected,
              farm.plant(crop).seconds < crop.requiredSeconds else { return false }
        finishSession()
        farm.selected = crop
        farm.selectedTopic = topic
        return true
    }

    public mutating func start(at uptime: TimeInterval, date: Date) {
        guard !running, !farm.ready else { return }
        if sessionID == nil {
            sessionID = UUID()
            sessionStart = date
        }
        farm.cultivationStarted = true
        anchor = Anchor(uptime: uptime, date: date)
    }

    /// Returns the crop exactly once when its timer crosses maturity.
    @discardableResult
    public mutating func advance(
        to uptime: TimeInterval, date: Date, calendar: Calendar, rate: Double = 1
    ) -> Crop? {
        guard let anchor, let sessionID, let sessionStart, uptime > anchor.uptime else { return nil }
        let crop = farm.selected
        var plant = farm.plant(crop)
        let remaining = crop.requiredSeconds - plant.seconds
        let elapsed = uptime - anchor.uptime
        let credited = min(remaining, elapsed * rate)
        guard credited > 0 else { return nil }
        let ripe = credited == remaining
        plant.seconds = ripe ? crop.requiredSeconds : plant.seconds + credited
        farm.plants[crop] = plant

        if farm.sessions.last?.id != sessionID {
            farm.sessions.append(StudySession(id: sessionID, crop: crop, startedAt: sessionStart, topic: farm.selectedTopic))
        }
        let index = farm.sessions.count - 1
        farm.sessions[index].seconds += credited
        // Uptime measures work even if the user adjusts the wall clock.
        // Project samples onto the calendar from the previous wall-clock reading.
        var cursor = anchor.date
        var secondsLeft = credited
        while secondsLeft > 0 {
            let day = calendar.startOfDay(for: cursor)
            guard let endOfDay = calendar.dateInterval(of: .day, for: cursor)?.end else {
                farm.sessions[index].days[day, default: 0] += secondsLeft
                break
            }
            let slice = min(secondsLeft, max(0, endOfDay.timeIntervalSince(cursor)) * rate)
            guard slice > 0 else {
                farm.sessions[index].days[day, default: 0] += secondsLeft
                break
            }
            farm.sessions[index].days[day, default: 0] += slice
            secondsLeft -= slice
            cursor = endOfDay
        }
        self.anchor = ripe ? nil : Anchor(uptime: uptime, date: date)
        return ripe ? crop : nil
    }

    @discardableResult
    public mutating func pause(
        at uptime: TimeInterval, date: Date, calendar: Calendar, rate: Double = 1
    ) -> Crop? {
        let ripe = advance(to: uptime, date: date, calendar: calendar, rate: rate)
        anchor = nil
        return ripe
    }

    public mutating func finishSession() {
        guard !running else { return }
        sessionID = nil
        sessionStart = nil
    }

    @discardableResult
    public mutating func harvest() -> Crop? {
        guard farm.ready else { return nil }
        let crop = farm.selected
        var plant = farm.plant(crop)
        plant.harvested += 1
        plant.seconds = 0
        farm.plants[crop] = plant
        farm.cultivationStarted = nil
        finishSession()
        return crop
    }

    /// The plant's growth resets. The time already recorded by the timer stays in history.
    @discardableResult
    public mutating func discardPlant() -> Bool {
        guard !running, farm.isCultivating else { return false }
        let crop = farm.selected
        var plant = farm.plant(crop)
        plant.seconds = 0
        farm.plants[crop] = plant
        farm.cultivationStarted = nil
        finishSession()
        return true
    }
}

public struct FarmStorage {
    public let file: URL

    public init(file: URL) { self.file = file }

    public func load() throws -> Farm {
        let data: Data
        do {
            data = try Data(contentsOf: file)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return Farm()
        }
        return try JSONDecoder().decode(Farm.self, from: data)
    }

    public func save(_ farm: Farm) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(farm).write(to: file, options: .atomic)
    }
}
