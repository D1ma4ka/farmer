#if os(macOS)
import Foundation
import OSLog
import StudyFarmCore
import WidgetKit

@MainActor
final class FarmWidgetBridge {
    private let storage: WidgetFarmStorage
    private let logger = Logger(subsystem: "app.studyfarm.local", category: "widget")
    private var published: WidgetFarmStatus?
    private var retryAt = Date.distantPast

    init(profile: URL) {
        storage = WidgetFarmStorage(profile: profile)
    }

    func update(farm: Farm, running: Bool, now: Date) {
        let status = WidgetFarmStatus(farm: farm, running: running, now: now)
        guard published?.matches(status) != true, now >= retryAt else { return }
        do {
            try storage.save(status)
            published = status
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            retryAt = now.addingTimeInterval(10)
            logger.error("Unable to publish the farm status: \(error.localizedDescription, privacy: .public)")
        }
    }
}
#endif
