#if os(macOS)
import SwiftUI
import StudyFarmCore

private let ink = Color(red: 0.13, green: 0.17, blue: 0.14)
let panel = Color(red: 0.17, green: 0.22, blue: 0.17)
private let cream = Color(red: 0.98, green: 0.93, blue: 0.82)
let muted = Color(red: 0.78, green: 0.80, blue: 0.69)
let gold = Color(red: 0.98, green: 0.79, blue: 0.45)

@MainActor
final class FarmWindowState: ObservableObject {
    @Published var pinned = false
    @Published var visible = false
    @Published var night = false
    @Published var showingSessionSetup = false
    var fromReview = false
    var reviewTopic: StudyTopic?

    func clearReview() {
        fromReview = false
        reviewTopic = nil
    }

    func updateLight(at date: Date = Date()) {
        let hour = Calendar.autoupdatingCurrent.component(.hour, from: date)
        let isNight = hour < 6 || hour >= 19
        if night != isNight { night = isNight }
    }
}

struct StudyView: View {
    @ObservedObject var model: FarmModel
    @ObservedObject var window: FarmWindowState
    @ObservedObject var weather: WeatherModel
    let togglePin: () -> Void
    let hideWindow: () -> Void
    let openBook: () -> Void
    @State private var confirmingDiscard = false

    private var moscowWeather: MoscowWeather? { weather.enabled ? weather.latest : nil }
    private var night: Bool {
        guard let reading = moscowWeather, reading.isRecent(at: .now) else { return window.night }
        return !reading.isDay
    }

    private var crop: Crop { model.farm.selected }
    private var seconds: TimeInterval { model.farm.plant(crop).seconds }
    private var progress: Double { seconds / crop.requiredSeconds }
    private var status: String {
        if model.saveError { return "Ошибка записи прогресса" }
        if model.farm.ready { return "Урожай созрел" }
        if model.running { return "Занятие \(clockText(model.sessionSeconds))" }
        if model.farm.isCultivating { return "На паузе" }
        return "Грядка ждёт"
    }

    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 10) {
                Label(crop.name, systemImage: "leaf.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(gold)
                    .accessibilityLabel("Культура: \(crop.name)")

                if model.accelerated {
                    Text("Тест ×3600")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(gold)
                }

                Spacer(minLength: 0)
                if model.farm.isCultivating && !model.running && !model.farm.ready {
                    toolbarButton("trash", "Удалить растение") { confirmingDiscard = true }
                }
                toolbarButton("book.closed", "Альбом и статистика", action: openBook)
                toolbarButton(window.pinned ? "pin.fill" : "pin", window.pinned ? "Открепить окно" : "Закрепить окно",
                              emphasized: window.pinned, action: togglePin)
                toolbarButton("menubar.arrow.up.rectangle", "Свернуть в строку меню", action: hideWindow)
            }
            .frame(height: 22)

            Label(model.farm.selectedTopic?.title ?? "Без темы", systemImage: "tag")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(muted)
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                .padding(.horizontal, 7)
                .background(panel, in: RoundedRectangle(cornerRadius: 5))

            FarmCanvas(
                crop: crop, stage: crop.stage(at: seconds), running: model.running,
                visible: window.visible, night: night, weather: moscowWeather?.condition ?? .clear,
                harvest: model.lastHarvest,
                harvestSequence: model.harvestSequence
            )
            .frame(width: 344, height: 144)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8).strokeBorder(cream.opacity(0.18), lineWidth: 1)
            }
            .accessibilityLabel("Ферма. \(night ? "Ночь" : "День"). \(crop.name), стадия \(crop.stage(at: seconds) + 1) из 6")
            .overlay(alignment: .topLeading) { weatherMenu.padding(6) }

            VStack(spacing: 5) {
                HStack {
                    Label(status, systemImage: statusIcon)
                        .labelStyle(.titleAndIcon)
                        .foregroundStyle(model.saveError ? Color.orange : gold)
                    Spacer()
                    Text("\(clockText(seconds)) / \(clockText(crop.requiredSeconds))")
                        .monospacedDigit()
                        .accessibilityLabel("Прошло \(durationText(seconds)) из \(durationText(crop.requiredSeconds))")
                }
                .font(.system(size: 11, weight: .medium))
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule().fill(cream.opacity(0.17))
                        Capsule().fill(gold).frame(width: geometry.size.width * progress)
                    }
                }
                .frame(height: 4)
                .accessibilityHidden(true)
            }

            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("До урожая")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(muted)
                    Text(clockText(crop.requiredSeconds - seconds, roundingUp: true))
                        .font(.system(size: 18, weight: .semibold, design: .monospaced))
                        .contentTransition(.identity)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 2)
                Button(action: primaryAction) {
                    Label(primaryTitle, systemImage: primaryIcon)
                        .font(.system(size: 12, weight: .semibold))
                        .frame(minWidth: 102)
                }
                .buttonStyle(GoldButton())
                .keyboardShortcut(.space, modifiers: [])
            }
            .frame(height: 34)

            HStack(spacing: 6) {
                Image(systemName: "sun.max")
                    .foregroundStyle(gold)
                    .accessibilityHidden(true)
                Text(model.encouragement)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(cream)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(action: model.nextEncouragement) {
                    Image(systemName: "arrow.clockwise")
                        .frame(width: 20, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Следующая фраза поддержки")
                .help("Следующая фраза поддержки")
            }
            .padding(.horizontal, 8)
            .frame(height: 32)
            .background(panel, in: RoundedRectangle(cornerRadius: 6))
        }
        .padding(8)
        .frame(width: 360, height: 327)
        .foregroundStyle(cream)
        .background(ink)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $window.showingSessionSetup, onDismiss: window.clearReview) {
            StudySessionSetup(model: model, fromReview: window.fromReview, reviewTopic: window.reviewTopic) {
                window.showingSessionSetup = false
            }
        }
        .alert("Удалить растение?", isPresented: $confirmingDiscard) {
            Button("Отмена", role: .cancel) {}
            Button("Удалить", role: .destructive) { model.discardPlant() }
        } message: {
            Text("Рост этого растения обнулится. Время занятия сохранится в истории.")
        }
    }

    private var weatherMenu: some View {
        let condition = moscowWeather?.condition
        let formatted = moscowWeather.map { "Москва  \(Int($0.temperature.rounded()))°" } ?? "Москва"
        let label: String
        if let reading = moscowWeather {
            label = "\(formatted), \(reading.condition.title.lowercased())"
                + (reading.isRecent(at: .now) ? "" : " · сохранённая погода")
        } else {
            label = weather.enabled ? "Москва · погода пока недоступна" : "Погода Москвы выключена"
        }
        return Menu {
            Text(label)
            Button(weather.enabled ? "Выключить погоду" : "Включить погоду") { weather.toggle() }
            Link("Open-Meteo · источник данных", destination: URL(string: "https://open-meteo.com/")!)
        } label: {
            Label(formatted, systemImage: condition == .clear && night ? "moon" : condition?.symbol ?? "cloud")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(cream)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(ink.opacity(0.9), in: RoundedRectangle(cornerRadius: 4))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel(label)
        .help(label)
    }

    private var statusIcon: String {
        if model.saveError { return "exclamationmark.triangle" }
        if model.farm.ready { return "sparkle" }
        if model.running { return "timer" }
        if model.farm.isCultivating { return "pause.circle" }
        return "leaf"
    }

    private var primaryTitle: String {
        if model.farm.ready { return "Собрать" }
        if model.running { return "Пауза" }
        return model.canContinue ? "Продолжить" : "Начать"
    }

    private var primaryIcon: String {
        if model.farm.ready { return "basket.fill" }
        return model.running ? "pause.fill" : "play.fill"
    }

    private func primaryAction() {
        if model.farm.ready { model.harvest() }
        else if model.running { model.pause() }
        else if model.canContinue { model.continueSession() }
        else {
            window.clearReview()
            window.showingSessionSetup = true
        }
    }

    private func toolbarButton(_ icon: String, _ title: String, emphasized: Bool = false,
                               action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(emphasized ? gold : cream)
                .frame(width: 21, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .help(title)
    }
}

@MainActor
private struct StudySessionSetup: View {
    private enum Step { case crop, topic }

    @ObservedObject var model: FarmModel
    let close: () -> Void
    private let locked: Bool
    @State private var step: Step
    @State private var crop: Crop
    @State private var topic: StudyTopic?

    init(model: FarmModel, fromReview: Bool, reviewTopic: StudyTopic?, close: @escaping () -> Void) {
        self.model = model
        self.close = close
        locked = model.farm.isCultivating
        _step = State(initialValue: locked ? .topic : .crop)
        _crop = State(initialValue: model.farm.selected)
        _topic = State(initialValue: fromReview ? reviewTopic : model.farm.selectedTopic)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(step == .crop ? "Что выращиваем?" : "Какая тема?")
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            if step == .topic {
                Label(crop.name, systemImage: "leaf.fill")
                    .font(.subheadline)
                    .foregroundStyle(gold)
            }

            ScrollView {
                if step == .crop { crops }
                else { topics }
            }

            if model.saveError {
                Text("Не удалось записать занятие. Попробуйте ещё раз.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            HStack {
                Button("Отмена", action: close)
                    .keyboardShortcut(.cancelAction)
                if step == .topic && !locked {
                    Button("Назад") { step = .crop }
                }
                Spacer()
                if step == .topic {
                    Button("Начать занятие") {
                        if model.beginSession(crop: crop, topic: topic) { close() }
                    }
                    .buttonStyle(GoldButton())
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(14)
        .frame(width: 350, height: 330)
        .foregroundStyle(cream)
        .background(ink)
        .preferredColorScheme(.dark)
    }

    private var crops: some View {
        LazyVStack(spacing: 5) {
            ForEach(Crop.allCases, id: \.self) { item in
                let seconds = model.farm.plant(item).seconds
                Button {
                    if seconds >= item.requiredSeconds {
                        if model.collect(item) { close() }
                    } else {
                        crop = item
                        step = .topic
                    }
                } label: {
                    HStack(spacing: 8) {
                        PlantImage(crop: item).frame(width: 32, height: 28)
                        Text(item.name).fontWeight(.medium)
                        Spacer(minLength: 4)
                        Text(cropDetail(item, seconds: seconds))
                            .font(.caption)
                            .foregroundStyle(muted)
                        Image(systemName: seconds >= item.requiredSeconds ? "basket" : "chevron.right")
                            .font(.caption)
                            .foregroundStyle(gold)
                    }
                    .padding(.horizontal, 7)
                    .frame(height: 32)
                    .background(panel, in: RoundedRectangle(cornerRadius: 5))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var topics: some View {
        LazyVStack(alignment: .leading, spacing: 5) {
            topicButton(nil)
            ForEach(StudyTopic.Group.allCases, id: \.self) { group in
                Text(group.rawValue)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(muted)
                    .padding(.top, 5)
                ForEach(group.topics, id: \.self) { topicButton($0) }
            }
        }
    }

    private func topicButton(_ option: StudyTopic?) -> some View {
        Button {
            topic = option
        } label: {
            HStack {
                Text(option?.title ?? "Без темы").font(.system(size: 12))
                Spacer()
                if topic == option { Image(systemName: "checkmark").foregroundStyle(gold) }
            }
            .padding(6)
            .background(panel, in: RoundedRectangle(cornerRadius: 4))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(topic == option ? .isSelected : [])
    }

    private func cropDetail(_ item: Crop, seconds: TimeInterval) -> String {
        if seconds >= item.requiredSeconds { return "Собрать урожай" }
        let duration = durationText(item.requiredSeconds)
        return seconds > 0 ? "\(durationText(seconds)) / \(duration)" : duration
    }
}

private struct GoldButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(ink)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(gold.opacity(configuration.isPressed ? 0.75 : 1), in: RoundedRectangle(cornerRadius: 6))
            .opacity(enabled ? 1 : 0.45)
    }
}

struct StudyBook: View {
    private enum Section: String, CaseIterable {
        case plants = "Коллекция", awards = "Награды", stats = "Статистика", history = "История"
        case plan = "План", reviews = "Повторение"
    }

    @ObservedObject var model: FarmModel
    @ObservedObject var preparation: PreparationModel
    let startReview: (StudyTopic?) -> Void
    @State private var section = Section.plants
    private var farm: Farm { model.farm }
    private var calendar: Calendar { .autoupdatingCurrent }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("Раздел альбома", selection: $section) {
                ForEach(Section.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            switch section {
            case .plants: collection
            case .awards: achievements
            case .stats: statistics
            case .history: history
            case .plan: OlympiadPlanView(model: preparation)
            case .reviews:
                ReviewQueueView(model: preparation, canStart: !model.running && !farm.ready, start: startReview)
            }
            if (section == .plan || section == .reviews), let error = preparation.error {
                Text(error).font(.caption).foregroundStyle(.orange)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(minWidth: 485, minHeight: 340)
        .foregroundStyle(cream)
        .background(ink)
        .preferredColorScheme(.dark)
    }

    private var collection: some View {
        VStack(alignment: .leading, spacing: 10) {
            let unlocked = Crop.allCases.filter { farm.plant($0).harvested > 0 }.count
            Text("Собрано культур: \(unlocked) из \(Crop.allCases.count)")
                .font(.subheadline)
                .foregroundStyle(muted)
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
                    ForEach(Crop.allCases, id: \.self) { crop in
                        let count = farm.plant(crop).harvested
                        HStack(spacing: 7) {
                            PlantImage(crop: crop)
                                .frame(width: 48, height: 42)
                                .saturation(count == 0 ? 0.25 : 1)
                                .opacity(count == 0 ? 0.46 : 1)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(crop.name).font(.system(size: 11, weight: .semibold))
                                Text("Урожай: \(count)").font(.caption).foregroundStyle(count == 0 ? muted : gold)
                            }
                            .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(5)
                        .background(panel, in: RoundedRectangle(cornerRadius: 7))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    private var achievements: some View {
        let progress = AchievementProgress(farm: farm, calendar: calendar)
        let count = Achievement.allCases.filter { progress.unlocked($0) }.count
        return VStack(alignment: .leading, spacing: 10) {
            Text("Открыто \(count) из \(Achievement.allCases.count)")
                .font(.subheadline)
                .foregroundStyle(muted)
            ScrollView {
                LazyVStack(spacing: 7) {
                    ForEach(Achievement.allCases, id: \.self) { award in
                        let unlocked = progress.unlocked(award)
                        HStack(spacing: 9) {
                            Image(systemName: award.symbol)
                                .foregroundStyle(unlocked ? gold : muted)
                                .frame(width: 28, height: 28)
                                .background(cream.opacity(0.08), in: RoundedRectangle(cornerRadius: 5))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(award.title).fontWeight(.semibold)
                                Text(award.requirement).font(.caption).foregroundStyle(muted)
                                if !unlocked {
                                    ProgressView(value: progress.fraction(award))
                                        .tint(gold)
                                        .accessibilityLabel("Прогресс достижения")
                                }
                            }
                            Spacer(minLength: 4)
                            if unlocked {
                                Label("Открыто", systemImage: "checkmark.seal.fill")
                                    .labelStyle(.iconOnly)
                                    .foregroundStyle(gold)
                            }
                        }
                        .padding(8)
                        .background(panel, in: RoundedRectangle(cornerRadius: 7))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    private var statistics: some View {
        let now = Date()
        let topics = farm.timeByTopic.sorted { lhs, rhs in
            if lhs.value == rhs.value { return lhs.key.title < rhs.key.title }
            return lhs.value > rhs.value
        }
        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Общее время подготовки").font(.subheadline).foregroundStyle(muted)
                    Text(durationText(farm.total)).font(.system(size: 28, weight: .semibold)).foregroundStyle(gold)
                }
                .padding(.vertical, 4)
                metric("Сегодня", durationText(farm.studyTime(.day, now: now, calendar: calendar)))
                metric("На этой неделе", durationText(farm.studyTime(.weekOfYear, now: now, calendar: calendar)))
                metric("В этом месяце", durationText(farm.studyTime(.month, now: now, calendar: calendar)))
                Divider()
                metric("Рекорд дней подряд", String(farm.longestStreak(calendar: calendar)))
                if !topics.isEmpty {
                    DisclosureGroup("Время по темам") {
                        VStack(spacing: 6) {
                            ForEach(topics, id: \.key) { entry in
                                metric(entry.key.title, durationText(entry.value))
                            }
                        }
                        .padding(.top, 6)
                    }
                }
            }
        }
    }

    private func metric(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(muted)
            Spacer()
            Text(value).monospacedDigit().foregroundStyle(cream)
        }
        .padding(7)
        .background(panel, in: RoundedRectangle(cornerRadius: 6))
    }

    private var history: some View {
        Group {
            if farm.sessions.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Учебных сессий пока нет").font(.headline)
                    Text("Первое занятие появится здесь после запуска таймера.").foregroundStyle(muted)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(panel, in: RoundedRectangle(cornerRadius: 7))
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(farm.sessions.reversed()) { session in
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(session.topic?.title ?? "Без темы").fontWeight(.medium)
                                    Text(session.crop.name).font(.caption).foregroundStyle(muted)
                                    Text(session.startedAt.formatted(.dateTime.day().month().year().hour().minute().locale(Locale(identifier: "ru_RU"))))
                                        .font(.caption)
                                        .foregroundStyle(muted)
                                }
                                Spacer()
                                Text(durationText(session.seconds)).foregroundStyle(gold).monospacedDigit()
                            }
                            .padding(8)
                            .background(panel, in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
            }
        }
    }
}
#endif
