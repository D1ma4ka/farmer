#if os(macOS)
import AppKit
import Combine
import Darwin
import StudyFarmCore
import SwiftUI
import UserNotifications

@main
enum StudyFarmMain {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, UNUserNotificationCenterDelegate {
    #if STUDYFARM_DEVELOPMENT
    private let accelerated = true
    #else
    private let accelerated = false
    #endif

    private var model: FarmModel?
    private var preparation: PreparationModel?
    private let weather = WeatherModel()
    private var setupOnLaunch = false
    private let state = FarmWindowState()
    private var farmWindow: NSWindow?
    private var bookWindow: NSWindow?
    private var statusItem: NSStatusItem?
    private var lightTimer: Timer?
    private var observers: [NSObjectProtocol] = []
    private var lockFD: Int32 = -1
    private var subscriptions = Set<AnyCancellable>()
    private var studyItem: NSMenuItem?
    private var finishItem: NSMenuItem?
    private var newStudyItems: [NSMenuItem] = []

    private var pinPreference: String { accelerated ? "development.pinWindow" : "pinWindow" }

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            let folder = try FileManager.default.url(
                for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
            ).appendingPathComponent(accelerated ? "StudyFarm Development" : "StudyFarm", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            guard secureProfile(folder) else {
                if lockFD >= 0 {
                    NSApp.terminate(nil)
                } else {
                    showError("Не удалось открыть хранилище StudyFarm", details: "Проверьте доступ к папке \(folder.path).")
                    NSApp.terminate(nil)
                }
                return
            }
            model = try FarmModel(storage: FarmStorage(file: folder.appendingPathComponent("farm.json")), accelerated: accelerated)
            preparation = PreparationModel(profile: folder)
        } catch {
            showError("Не удалось открыть данные StudyFarm", details: error.localizedDescription)
            NSApp.terminate(nil)
            return
        }

        UNUserNotificationCenter.current().delegate = self
        state.pinned = UserDefaults.standard.bool(forKey: pinPreference)
        installMenus()
        observeWorkspace()
        showFarm()
        if setupOnLaunch { beginSessionSetup() }
    }

    private func secureProfile(_ folder: URL) -> Bool {
        lockFD = open(folder.appendingPathComponent("profile.lock").path, O_CREAT | O_RDWR, 0o600)
        guard lockFD >= 0 else { return false }
        if flock(lockFD, LOCK_EX | LOCK_NB) == 0 { return true }
        let alreadyRunning = errno == EWOULDBLOCK
        if alreadyRunning {
            if let identifier = Bundle.main.bundleIdentifier {
                let currentPID = ProcessInfo.processInfo.processIdentifier
                NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
                    .first { $0.processIdentifier != currentPID }?
                    .activate(options: [.activateAllWindows])
            }
        } else {
            close(lockFD)
            lockFD = -1
        }
        return false
    }

    private func installMenus() {
        let main = NSMenu()
        let appRoot = NSMenuItem()
        let app = NSMenu()
        app.autoenablesItems = false
        app.addItem(command("Показать ферму", #selector(showFarm), key: "1"))
        let newWithShortcut = command("Новое занятие…", #selector(beginSessionSetup), key: "n")
        app.addItem(newWithShortcut)
        newStudyItems.append(newWithShortcut)
        app.addItem(command("Альбом и статистика", #selector(showBook), key: "2"))
        app.addItem(command("Свернуть в строку меню", #selector(hideFarm)))
        app.addItem(command("Закрыть окно", #selector(closeKeyWindow), key: "w"))
        app.addItem(.separator())
        app.addItem(command("Выйти из StudyFarm", #selector(quit), key: "q"))
        appRoot.submenu = app
        main.addItem(appRoot)
        NSApp.mainMenu = main

        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(command("Показать ферму", #selector(showFarm)))
        let study = command("Начать занятие", #selector(studyAction))
        menu.addItem(study)
        let newFromStatusMenu = command("Новое занятие…", #selector(beginSessionSetup))
        menu.addItem(newFromStatusMenu)
        newStudyItems.append(newFromStatusMenu)
        studyItem = study
        let finish = command("Завершить занятие", #selector(finishSession))
        menu.addItem(finish)
        finishItem = finish
        menu.addItem(command("Альбом и статистика", #selector(showBook)))
        menu.addItem(.separator())
        menu.addItem(command("Выйти из StudyFarm", #selector(quit), key: "q"))
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.menu = menu
        item.button?.imagePosition = .imageLeft
        statusItem = item

        if let model {
            model.$farm.combineLatest(model.$running, model.$sessionSeconds)
                .sink { [weak self] farm, running, sessionSeconds in
                    self?.refreshStatus(farm: farm, running: running, sessionSeconds: sessionSeconds)
                }
                .store(in: &subscriptions)
        }
    }

    private func refreshStatus(farm: Farm, running: Bool, sessionSeconds: TimeInterval) {
        let crop = farm.selected
        let symbol = farm.ready ? "basket.fill" : "leaf.fill"
        let button = statusItem?.button
        if button?.image?.accessibilityDescription != symbol {
            button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: symbol)
            button?.image?.isTemplate = true
        }
        let left = crop.requiredSeconds - farm.plant(crop).seconds
        let minutes = Int(ceil(left / 60))
        let title = running ? " \(minutes) мин" : ""
        if button?.title != title { button?.title = title }
        button?.toolTip = accelerated ? "StudyFarm · режим разработки" : "StudyFarm"
        button?.setAccessibilityLabel(farm.ready ? "StudyFarm: урожай созрел" : "StudyFarm")
        studyItem?.title = farm.ready ? "Собрать урожай" : running ? "Пауза" :
            farm.isCultivating ? "Продолжить занятие" : "Начать занятие…"
        for item in newStudyItems { item.isEnabled = !farm.isCultivating }
        finishItem?.isEnabled = running || sessionSeconds > 0
    }

    private func command(_ title: String, _ selector: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: selector, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func studyAction() {
        guard let model else { return }
        if model.farm.ready { model.harvest() }
        else if model.running { model.pause() }
        else if model.canContinue { model.continueSession() }
        else { beginSessionSetup() }
    }

    @objc private func beginSessionSetup() {
        guard let model else {
            setupOnLaunch = true
            return
        }
        showFarm()
        if !model.running && !model.farm.isCultivating {
            state.clearReview()
            state.showingSessionSetup = true
        }
    }

    private func startReview(_ topic: StudyTopic?) {
        guard let model, !model.running, !model.farm.ready else { return }
        showFarm()
        if state.showingSessionSetup { return }
        state.fromReview = true
        state.reviewTopic = topic
        state.showingSessionSetup = true
    }

    @objc private func finishSession() { model?.finish() }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func closeKeyWindow() { NSApp.keyWindow?.performClose(nil) }

    @objc private func showFarm() {
        guard let model else { return }
        if farmWindow == nil {
            let content = StudyView(model: model, window: state, weather: weather, togglePin: { [weak self] in self?.togglePin() },
                                    hideWindow: { [weak self] in self?.hideFarm() },
                                    openBook: { [weak self] in self?.showBook() })
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 360, height: 327),
                styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false
            )
            window.title = accelerated ? "StudyFarm · разработка" : "StudyFarm"
            window.appearance = NSAppearance(named: .darkAqua)
            window.contentView = NSHostingView(rootView: content)
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.collectionBehavior = [.managed, .fullScreenAuxiliary]
            window.center()
            window.setFrameAutosaveName(accelerated ? "StudyFarmDevWindow" : "StudyFarmWindow")
            farmWindow = window
            applyPin()
        }
        state.updateLight()
        if farmWindow?.isMiniaturized == true { farmWindow?.deminiaturize(nil) }
        farmWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        refreshVisibility()
    }

    @objc private func hideFarm() {
        state.showingSessionSetup = false
        farmWindow?.orderOut(nil)
        refreshVisibility()
    }

    @objc private func showBook() {
        guard let model, let preparation else { return }
        if bookWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 530, height: 425),
                styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false
            )
            window.title = "Альбом StudyFarm"
            window.contentMinSize = NSSize(width: 485, height: 340)
            window.appearance = NSAppearance(named: .darkAqua)
            window.contentView = NSHostingView(rootView: StudyBook(
                model: model, preparation: preparation, startReview: { [weak self] in self?.startReview($0) }
            ))
            window.isReleasedWhenClosed = false
            window.center()
            bookWindow = window
        }
        if bookWindow?.isMiniaturized == true { bookWindow?.deminiaturize(nil) }
        bookWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func togglePin() {
        state.pinned.toggle()
        UserDefaults.standard.set(state.pinned, forKey: pinPreference)
        applyPin()
    }

    private func applyPin() { farmWindow?.level = state.pinned ? .floating : .normal }

    private func observeWorkspace() {
        let center = NSWorkspace.shared.notificationCenter
        observers.append(center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) {
            [weak self] _ in
            MainActor.assumeIsolated {
                self?.model?.pause()
                self?.state.visible = false
                self?.stopLightTimer()
            }
        })
        observers.append(center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) {
            [weak self] _ in
            MainActor.assumeIsolated { self?.refreshVisibility() }
        })
    }

    private func refreshVisibility() {
        let visible = farmWindow?.isVisible == true && farmWindow?.isMiniaturized == false
            && farmWindow?.occlusionState.contains(.visible) == true && !NSApp.isHidden
        if state.visible != visible { state.visible = visible }
        if visible {
            state.updateLight()
            weather.refresh()
            guard lightTimer == nil else { return }
            let timer = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.state.updateLight()
                    self?.weather.refresh()
                }
            }
            timer.tolerance = 1
            lightTimer = timer
            RunLoop.main.add(timer, forMode: .common)
        } else {
            stopLightTimer()
        }
    }

    private func stopLightTimer() {
        lightTimer?.invalidate()
        lightTimer = nil
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if sender === farmWindow {
            model?.pause()
            hideFarm()
            return false
        }
        return true
    }

    func windowDidChangeOcclusionState(_ notification: Notification) { refreshVisibility() }
    func windowDidMiniaturize(_ notification: Notification) { refreshVisibility() }
    func windowDidDeminiaturize(_ notification: Notification) { refreshVisibility() }
    func applicationDidHide(_ notification: Notification) { refreshVisibility() }
    func applicationDidUnhide(_ notification: Notification) { refreshVisibility() }

    func application(_ application: NSApplication, open urls: [URL]) {
        let routes = urls.filter { $0.scheme == "studyfarm" }.compactMap(\.host)
        if routes.contains("start") { beginSessionSetup() }
        else if routes.contains("farm") { showFarm() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showFarm()
        return true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if model?.pause() == false {
            showError("Прогресс пока не записан", details: "Проверьте свободное место и доступ к папке приложения, затем повторите выход.")
            return .terminateCancel
        }
        return .terminateNow
    }

    func applicationWillTerminate(_ notification: Notification) {
        stopLightTimer()
        let center = NSWorkspace.shared.notificationCenter
        for observer in observers { center.removeObserver(observer) }
        if lockFD >= 0 { close(lockFD) }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    private func showError(_ title: String, details: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = details
        alert.addButton(withTitle: "ОК")
        alert.runModal()
    }
}
#endif
