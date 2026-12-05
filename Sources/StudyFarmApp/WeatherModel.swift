#if os(macOS)
import Combine
import Foundation
import StudyFarmCore

@MainActor
final class WeatherModel: ObservableObject {
    private static let setting = "moscowWeatherEnabled"
    private static let cache = "lastMoscowWeather"
    private let session: URLSession
    private var request: Task<Void, Never>?
    private var generation = 0
    private var nextRequest = Date.distantPast
    @Published private(set) var latest: MoscowWeather?
    @Published private(set) var enabled: Bool

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource = 15
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: config)
        enabled = UserDefaults.standard.object(forKey: Self.setting) as? Bool ?? true
        if let data = UserDefaults.standard.data(forKey: Self.cache) {
            latest = try? JSONDecoder().decode(MoscowWeather.self, from: data)
        }
    }

    func toggle() {
        enabled.toggle()
        UserDefaults.standard.set(enabled, forKey: Self.setting)
        if enabled {
            nextRequest = .distantPast
            refresh()
        } else {
            generation += 1
            request?.cancel()
            request = nil
        }
    }

    func refresh() {
        guard enabled, request == nil, Date() >= nextRequest else { return }
        let current = generation
        request = Task {
            defer { if generation == current { request = nil } }
            do {
                let (data, response) = try await session.data(from: MoscowWeather.endpoint)
                guard !Task.isCancelled, generation == current else { return }
                guard let response = response as? HTTPURLResponse, response.statusCode == 200 else {
                    throw URLError(.badServerResponse)
                }
                let weather = try MoscowWeather.decodeResponse(data, fetchedAt: .now)
                latest = weather
                if let encoded = try? JSONEncoder().encode(weather) {
                    UserDefaults.standard.set(encoded, forKey: Self.cache)
                }
                nextRequest = .now.addingTimeInterval(30 * 60)
            } catch {
                if generation == current { nextRequest = .now.addingTimeInterval(5 * 60) }
            }
        }
    }
}
#endif
