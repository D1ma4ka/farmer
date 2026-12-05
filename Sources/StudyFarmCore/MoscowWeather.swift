import Foundation

public enum FarmWeather: String, CaseIterable, Hashable {
    case clear, cloudy, fog, rain, snow, storm

    public init?(wmoCode: Int) {
        switch wmoCode {
        case 0: self = .clear
        case 1...3: self = .cloudy
        case 45, 48: self = .fog
        case 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80...82: self = .rain
        case 71, 73, 75, 77, 85, 86: self = .snow
        case 95, 96, 99: self = .storm
        default: return nil
        }
    }

    public var title: String {
        switch self {
        case .clear: return "Ясно"
        case .cloudy: return "Облачно"
        case .fog: return "Туман"
        case .rain: return "Дождь"
        case .snow: return "Снег"
        case .storm: return "Гроза"
        }
    }

    public var symbol: String {
        switch self {
        case .clear: return "sun.max"
        case .cloudy: return "cloud"
        case .fog: return "cloud.fog"
        case .rain: return "cloud.rain"
        case .snow: return "cloud.snow"
        case .storm: return "cloud.bolt.rain"
        }
    }

    public var hasPrecipitation: Bool { self == .rain || self == .snow || self == .storm }
}

public struct MoscowWeather: Codable, Equatable {
    public static let endpoint = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=55.7558&longitude=37.6176&current=temperature_2m,weather_code,is_day&timezone=Europe%2FMoscow")!
    public let temperature: Double
    public let weatherCode: Int
    public let isDay: Bool
    public let fetchedAt: Date
    public var condition: FarmWeather { FarmWeather(wmoCode: weatherCode) ?? .clear }

    private struct Response: Decodable {
        let current: Current

        struct Current: Decodable {
            let temperature: Double
            let code: Int
            let day: Int

            enum CodingKeys: String, CodingKey {
                case temperature = "temperature_2m", code = "weather_code", day = "is_day"
            }
        }
    }

    public static func decodeResponse(_ data: Data, fetchedAt: Date) throws -> Self {
        let current = try JSONDecoder().decode(Response.self, from: data).current
        guard FarmWeather(wmoCode: current.code) != nil, (-100...100).contains(current.temperature),
              current.day == 0 || current.day == 1 else {
            throw URLError(.cannotParseResponse)
        }
        return Self(temperature: current.temperature, weatherCode: current.code, isDay: current.day == 1, fetchedAt: fetchedAt)
    }

    public func isRecent(at date: Date) -> Bool { abs(date.timeIntervalSince(fetchedAt)) <= 3600 }
}
