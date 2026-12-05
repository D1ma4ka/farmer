import SwiftUI
import WidgetKit
import StudyFarmCore

private struct FarmEntry: TimelineEntry {
    let date: Date
    let phrase: String
    let night: Bool

    init(date: Date, phrase: String? = nil, calendar: Calendar = .autoupdatingCurrent) {
        self.date = date
        self.phrase = phrase ?? Encouragement.daily(at: date, calendar: calendar)
        let hour = calendar.component(.hour, from: date)
        night = hour < 6 || hour >= 19
    }
}

private struct FarmTimeline: TimelineProvider {
    func placeholder(in context: Context) -> FarmEntry {
        FarmEntry(date: .now, phrase: Encouragement.phrases[0])
    }

    func getSnapshot(in context: Context, completion: @escaping (FarmEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : FarmEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FarmEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.autoupdatingCurrent
        let today = calendar.startOfDay(for: now)
        let days = (0...6).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let upcoming = days.flatMap { day in
            [0, 6, 19].compactMap { hour in
                calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)
            }
        }.filter { $0 > now }.sorted()
        let entries = [now] + upcoming
        completion(Timeline(entries: entries.map { FarmEntry(date: $0, calendar: calendar) }, policy: .atEnd))
    }
}

private struct FarmWidgetCard: View {
    private static let dayLandscape = PixelArt.farm(night: false).cgImage
    private static let nightLandscape = PixelArt.farm(night: true).cgImage
    private static let pumpkin = PixelArt.plant(.pumpkin, stage: 5).cgImage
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
        .widgetURL(URL(string: showsEncouragement ? "studyfarm://farm" : "studyfarm://start"))
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(decorative: Self.pumpkin, scale: 1)
                    .resizable().interpolation(.none).frame(width: 24, height: 21)
                Text("StudyFarm")
                    .font(.caption.weight(.semibold))
            }
            if showsEncouragement {
                Text(entry.phrase)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(4)
                    .minimumScaleFactor(0.8)
                    .layoutPriority(1)
            }
            Spacer(minLength: 0)
            Image(decorative: entry.night ? Self.nightLandscape : Self.dayLandscape, scale: 1)
                .resizable().interpolation(.none).scaledToFill()
                .frame(height: showsEncouragement ? 28 : 57)
                .frame(maxWidth: .infinity)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 5))
            if !showsEncouragement {
                Label("Начать занятие", systemImage: "play.fill")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
        }
        .foregroundStyle(cream)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct EncouragementWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StudyFarm.DailyEncouragement", provider: FarmTimeline()) { entry in
            FarmWidgetCard(entry: entry, showsEncouragement: true)
        }
        .configurationDisplayName("Поддержка")
        .description("Ферма и новая фраза поддержки каждый день.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct StartStudyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StudyFarm.StartStudy", provider: FarmTimeline()) { entry in
            FarmWidgetCard(entry: entry, showsEncouragement: false)
        }
        .configurationDisplayName("Начать занятие")
        .description("Дневная или ночная ферма. Нажмите, чтобы выбрать культуру и тему.")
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
