import Foundation
import XCTest
@testable import StudyFarmCore

final class MoscowWeatherTests: XCTestCase {
    func testOpenMeteoResponseAndCacheRoundTrip() throws {
        let data = Data(#"{"current":{"time":"2026-12-05T18:00","temperature_2m":-6.4,"weather_code":71,"is_day":0}}"#.utf8)
        let now = Date(timeIntervalSince1970: 1_767_225_600)
        let weather = try MoscowWeather.decodeResponse(data, fetchedAt: now)
        XCTAssertEqual(weather.condition, .snow)
        XCTAssertEqual(weather.temperature, -6.4)
        XCTAssertFalse(weather.isDay)
        XCTAssertTrue(weather.isRecent(at: now.addingTimeInterval(1800)))
        XCTAssertFalse(weather.isRecent(at: now.addingTimeInterval(3700)))
        XCTAssertEqual(try JSONDecoder().decode(MoscowWeather.self, from: JSONEncoder().encode(weather)), weather)
    }

    func testWeatherCodesGiveDistinctFarmArt() {
        let conditions: [FarmWeather] = [0, 3, 45, 80, 85, 95].compactMap(FarmWeather.init(wmoCode:))
        XCTAssertEqual(conditions, [.clear, .cloudy, .fog, .rain, .snow, .storm])
        XCTAssertNil(FarmWeather(wmoCode: -1))
        XCTAssertEqual(Set(conditions.map { PixelArt.farm(night: false, weather: $0).rgba }).count, 6)
        for condition in conditions where condition.hasPrecipitation {
            let frame = PixelArt.precipitation(condition, frame: 1).rgba
            XCTAssertNotEqual(frame, PixelArt.precipitation(condition, frame: 2).rgba)
            XCTAssertEqual(frame, PixelArt.precipitation(condition, frame: 1 + PixelArt.precipitationFrames).rgba)
        }
    }
}
