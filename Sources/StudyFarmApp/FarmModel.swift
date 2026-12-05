#if os(macOS)
import AppKit
import Combine
import StudyFarmCore
import UserNotifications

@MainActor
final class FarmModel: ObservableObject {
    @Published private(set) var farm: Farm
    @Published private(set) var running = false
    @Published private(set) var sessionSeconds: TimeInterval = 0
    @Published private(set) var lastHarvest: Crop?
    @Published private(set) var harvestSequence = 0
    @Published private(set) var saveError = false
    @Published private(set) var encouragement = Encouragement.phrases[0]

    private var clock: StudyClock
    private let storage: FarmStorage
    private let widget: FarmWidgetBridge?
    private var saved: Farm
    private var ticker: Timer?
    private var pendingNotification: Crop?
    private var requestedNotifications = false
    private var encouragementIndex = 0
    let accelerated: Bool

    init(storage: FarmStorage, accelerated: Bool) throws {
        let farm = try storage.load()
        self.storage = storage
        self.farm = farm
        saved = farm
        clock = StudyClock(farm: farm)
        self.accelerated = accelerated
        widget = accelerated ? nil : FarmWidgetBridge(profile: storage.file.deletingLastPathComponent())
        widget?.update(farm: farm, running: false, now: Date())
    }

    private var rate: Double { accelerated ? 3600 : 1 }

    var canContinue: Bool { !running && !farm.ready && farm.isCultivating }

    func beginSession(crop: Crop, topic: StudyTopic?) -> Bool {
        guard !clock.running, persist() else { return false }
        var proposed = clock
        guard proposed.prepareSession(crop: crop, topic: topic) else { return false }
        return startTimer(proposed)
    }

    func continueSession() {
        guard canContinue, persist() else { return }
        _ = startTimer(clock)
    }

    private func startTimer(_ prepared: StudyClock) -> Bool {
        var proposed = prepared
        proposed.start(at: ProcessInfo.processInfo.systemUptime, date: Date())
        guard proposed.running, commit(proposed) else { return false }
        nextEncouragement()
        manageTicker()
        if !requestedNotifications && !accelerated {
            requestedNotifications = true
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
        return true
    }

    @discardableResult
    func pause() -> Bool {
        checkpoint(pausing: true)
    }

    func finish() {
        _ = pause()
        clock.finishSession()
        publish()
    }

    func harvest() {
        _ = collect(farm.selected)
    }

    func collect(_ crop: Crop) -> Bool {
        guard !clock.running, !farm.isCultivating || crop == farm.selected, persist() else { return false }
        var proposed = clock
        proposed.select(crop)
        guard proposed.harvest() != nil, commit(proposed) else { return false }
        lastHarvest = crop
        harvestSequence += 1
        nextEncouragement()
        return true
    }

    func discardPlant() {
        guard pause() else { return }
        var proposed = clock
        if proposed.discardPlant() { _ = commit(proposed) }
    }

    func nextEncouragement() {
        encouragementIndex = (encouragementIndex + 1) % Encouragement.phrases.count
        encouragement = Encouragement.phrases[encouragementIndex]
    }

    @discardableResult
    private func checkpoint(pausing: Bool = false) -> Bool {
        let now = Date()
        let uptime = ProcessInfo.processInfo.systemUptime
        let calendar = Calendar.autoupdatingCurrent
        let ripe = pausing
            ? clock.pause(at: uptime, date: now, calendar: calendar, rate: rate)
            : clock.advance(to: uptime, date: now, calendar: calendar, rate: rate)
        if let ripe { pendingNotification = ripe }
        let didSave = persist()
        publish()
        manageTicker()
        return didSave
    }

    private func manageTicker() {
        if clock.running || saved != clock.farm {
            guard ticker == nil else { return }
            let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { _ = self?.checkpoint() }
            }
            timer.tolerance = 0.1
            ticker = timer
            RunLoop.main.add(timer, forMode: .common)
        } else {
            ticker?.invalidate()
            ticker = nil
        }
    }

    private func persist() -> Bool {
        if saved != clock.farm || saveError {
            do {
                try storage.save(clock.farm)
                saved = clock.farm
            } catch {
                if !saveError { saveError = true }
                return false
            }
        }
        if saveError { saveError = false }
        if let crop = pendingNotification {
            pendingNotification = nil
            if !accelerated { notify(crop) }
        }
        return true
    }

    private func commit(_ proposed: StudyClock) -> Bool {
        do {
            try storage.save(proposed.farm)
            saved = proposed.farm
            clock = proposed
            publish()
            return true
        } catch {
            if !saveError { saveError = true }
            return false
        }
    }

    private func publish() {
        if farm != clock.farm { farm = clock.farm }
        if running != clock.running { running = clock.running }
        if sessionSeconds != clock.currentSessionSeconds { sessionSeconds = clock.currentSessionSeconds }
        widget?.update(farm: clock.farm, running: clock.running, now: Date())
    }

    private func notify(_ crop: Crop) {
        let content = UNMutableNotificationContent()
        content.title = "Урожай созрел"
        content.body = "\(crop.name) ждёт вас на ферме."
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { _ in }
    }
}

func clockText(_ seconds: TimeInterval, roundingUp: Bool = false) -> String {
    let count = max(0, Int(roundingUp ? seconds.rounded(.up) : seconds.rounded(.down)))
    let minutes = (count / 60) % 60
    let rest = count % 60
    if count >= 3600 { return String(format: "%d:%02d:%02d", count / 3600, minutes, rest) }
    return String(format: "%02d:%02d", minutes, rest)
}

func durationText(_ seconds: TimeInterval) -> String {
    let count = max(0, Int(seconds))
    if count < 60 { return "\(count) с" }
    if count < 3600 { return "\(count / 60) мин" }
    let minutes = count / 60 % 60
    return minutes == 0 ? "\(count / 3600) ч" : "\(count / 3600) ч \(minutes) мин"
}
#endif
