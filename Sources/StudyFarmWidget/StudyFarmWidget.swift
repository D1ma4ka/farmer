import SwiftUI
import WidgetKit
import StudyFarmCore

private struct FarmEntry: TimelineEntry {
    let date: Date
    let phrase: String

    init(date: Date, phrase: String? = nil, calendar: Calendar = .autoupdatingCurrent) {
        self.date = date
        self.phrase = phrase ?? Encouragement.daily(at: date, calendar: calendar)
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
        let upcoming = (1...7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let entries = [now] + upcoming
        completion(Timeline(entries: entries.map { FarmEntry(date: $0, calendar: calendar) }, policy: .atEnd))
    }
}

private struct FarmWidgetView: View {
    private static let landscape = PixelArt.farm(night: false).cgImage
    private static let pumpkin = PixelArt.plant(.pumpkin, stage: 5).cgImage
    private let ink = Color(red: 0.13, green: 0.17, blue: 0.14)
    private let cream = Color(red: 0.98, green: 0.93, blue: 0.82)
    let entry: FarmEntry

    var body: some View {
        Group {
            if #available(macOS 14.0, *) {
                card.containerBackground(ink, for: .widget)
            } else {
                card.padding(12).background(ink)
            }
        }
        .widgetURL(URL(string: "studyfarm://farm"))
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Image(decorative: Self.pumpkin, scale: 1)
                    .resizable().interpolation(.none).frame(width: 24, height: 21)
                Text("StudyFarm")
                    .font(.caption.weight(.semibold))
            }
            Text(entry.phrase)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(4)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(decorative: Self.landscape, scale: 1)
                .resizable().interpolation(.none).scaledToFill()
                .frame(height: 37)
                .frame(maxWidth: .infinity)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 5))
        }
        .foregroundStyle(cream)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

@main
struct StudyFarmWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StudyFarm.DailyEncouragement", provider: FarmTimeline()) { entry in
            FarmWidgetView(entry: entry)
        }
        .configurationDisplayName("StudyFarm")
        .description("Пиксельная ферма и новая фраза поддержки каждый день.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
