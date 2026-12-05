import Darwin
import SwiftUI
import WidgetKit
import StudyFarmCore

private struct FarmEntry: TimelineEntry {
    let date: Date
    let phrase: String
    let night: Bool
    let farm: WidgetFarmStatus

    init(date: Date, farm: WidgetFarmStatus, phrase: String? = nil, calendar: Calendar = .autoupdatingCurrent) {
        self.date = date
        self.farm = farm.at(date)
        self.phrase = phrase ?? Encouragement.daily(at: date, calendar: calendar)
        let hour = calendar.component(.hour, from: date)
        night = hour < 6 || hour >= 19
    }
}

private struct FarmTimeline: TimelineProvider {
    private func readFarm() -> WidgetFarmStatus {
        // WidgetKit's sandbox has its own home; the read-only snapshot lives in the user's home.
        guard let user = getpwuid(getuid()), let directory = user.pointee.pw_dir else { return .empty }
        let profile = URL(fileURLWithPath: String(cString: directory), isDirectory: true)
            .appendingPathComponent("Library/Application Support/StudyFarm", isDirectory: true)
        return (try? WidgetFarmStorage(profile: profile).load()) ?? .empty
    }

    func placeholder(in context: Context) -> FarmEntry {
        FarmEntry(date: .now, farm: .paused(.wheat, remaining: 1500), phrase: Encouragement.phrases[0])
    }

    func getSnapshot(in context: Context, completion: @escaping (FarmEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : FarmEntry(date: .now, farm: readFarm()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FarmEntry>) -> Void) {
        let now = Date()
        let farm = readFarm()
        let calendar = Calendar.autoupdatingCurrent
        let today = calendar.startOfDay(for: now)
        let days = (0...6).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        var upcoming = days.flatMap { day in
            [0, 6, 19].compactMap { hour in
                calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)
            }
        }
        if let deadline = farm.deadline { upcoming.append(deadline) }
        let entries = [now] + Set(upcoming.filter { $0 > now }).sorted()
        completion(Timeline(entries: entries.map { FarmEntry(date: $0, farm: farm, calendar: calendar) }, policy: .atEnd))
    }
}

private struct FarmWidgetCard: View {
    private static let dayLandscape = PixelArt.farm(night: false).cgImage
    private static let nightLandscape = PixelArt.farm(night: true).cgImage
    private static let crops = Dictionary(uniqueKeysWithValues: Crop.allCases.map {
        ($0, PixelArt.plant($0, stage: 5).cgImage)
    })
    private let ink = Color(red: 0.13, green: 0.17, blue: 0.14)
    private let cream = Color(red: 0.98, green: 0.93, blue: 0.82)
    let entry: FarmEntry
    let showsEncouragement: Bool

    var body: some View {
        Group {
            if #available(macOS 14.0, *) {
                card.containerBackground(ink, for: .widget)
            } else {
                card.padding(12).background(ink)
            }
        }
        .widgetURL(URL(string: showsEncouragement || entry.farm.crop != nil ? "studyfarm://farm" : "studyfarm://start"))
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                if let sprite = Self.crops[entry.farm.crop ?? .pumpkin] {
                    Image(decorative: sprite, scale: 1)
                        .resizable().interpolation(.none).frame(width: 24, height: 21)
                }
                Text(entry.farm.crop?.name ?? "StudyFarm")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
            if entry.farm.crop != nil { status }
            if showsEncouragement {
                Text(entry.phrase)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(entry.farm.crop == nil ? 4 : 2)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
            if entry.farm.crop == nil || !showsEncouragement {
                Image(decorative: entry.night ? Self.nightLandscape : Self.dayLandscape, scale: 1)
                    .resizable().interpolation(.none).scaledToFill()
                    .frame(height: entry.farm.crop != nil || showsEncouragement ? 24 : 52)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 5))
            }
            if !showsEncouragement && entry.farm.crop == nil {
                Label("Начать занятие", systemImage: "play.fill")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
        }
        .foregroundStyle(cream)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private var status: some View {
        switch entry.farm {
        case .growing(_, let deadline):
            Text("До урожая").font(.caption)
            Text(timerInterval: entry.date...deadline, countsDown: true)
                .font(.system(size: 19, weight: .semibold, design: .monospaced))
        case .paused(_, let remaining):
            Text("На паузе").font(.caption)
            let minutes = Int(ceil(remaining / 60))
            if minutes >= 60 {
                Text("Осталось \(minutes / 60) ч \(minutes % 60) мин")
                    .font(.system(size: 12, weight: .semibold))
            } else {
                Text("Осталось \(minutes) мин")
                    .font(.system(size: 12, weight: .semibold))
            }
        case .ready:
            Label("Урожай созрел", systemImage: "basket.fill")
                .font(.system(size: 12, weight: .semibold))
        case .empty:
            EmptyView()
        }
    }
}

private struct EncouragementWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StudyFarm.DailyEncouragement", provider: FarmTimeline()) { entry in
            FarmWidgetCard(entry: entry, showsEncouragement: true)
        }
        .configurationDisplayName("Поддержка")
        .description("Фраза дня и обратный отсчёт до урожая.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct StartStudyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StudyFarm.StartStudy", provider: FarmTimeline()) { entry in
            FarmWidgetCard(entry: entry, showsEncouragement: false)
        }
        .configurationDisplayName("Начать занятие")
        .description("Время до урожая. Нажмите, чтобы открыть ферму или начать занятие.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct StudyFarmWidgets: WidgetBundle {
    var body: some Widget {
        EncouragementWidget()
        StartStudyWidget()
    }
}
