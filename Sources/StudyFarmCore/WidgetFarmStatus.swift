import Foundation

/// A snapshot for WidgetKit. It contains no session history or topic.
public enum WidgetFarmStatus: Codable, Equatable {
    case empty
    case growing(Crop, deadline: Date)
    case paused(Crop, remaining: TimeInterval)
    case ready(Crop)

    public init(farm: Farm, running: Bool, now: Date) {
        let crop = farm.selected
        let remaining = max(0, crop.requiredSeconds - farm.plant(crop).seconds)
        if !farm.isCultivating { self = .empty }
        else if remaining == 0 { self = .ready(crop) }
        else if running { self = .growing(crop, deadline: now.addingTimeInterval(remaining)) }
        else { self = .paused(crop, remaining: remaining) }
    }

    public var crop: Crop? {
        switch self {
        case .empty: return nil
        case .growing(let crop, _), .paused(let crop, _), .ready(let crop): return crop
        }
    }

    public var deadline: Date? {
        if case .growing(_, let deadline) = self { return deadline }
        return nil
    }

    public func at(_ date: Date) -> WidgetFarmStatus {
        if case .growing(let crop, let deadline) = self, deadline <= date { return .ready(crop) }
        return self
    }

    public func matches(_ other: WidgetFarmStatus) -> Bool {
        if case .growing(let crop, let end) = self, case .growing(let otherCrop, let otherEnd) = other {
            return crop == otherCrop && abs(end.timeIntervalSince(otherEnd)) < 2
        }
        return self == other
    }
}

public struct WidgetFarmStorage {
    private let file: URL

    public init(profile: URL) {
        file = profile.appendingPathComponent("Widget", isDirectory: true).appendingPathComponent("status.json")
    }

    public func load() throws -> WidgetFarmStatus {
        try JSONDecoder().decode(WidgetFarmStatus.self, from: Data(contentsOf: file))
    }

    public func save(_ status: WidgetFarmStatus) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(status).write(to: file, options: .atomic)
    }
}
