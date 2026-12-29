import ForUSCore
import SwiftUI
import WidgetKit

@main struct ForUSWidgets: WidgetBundle { var body: some Widget { GlanceWidget() } }

struct GlanceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "glance", provider: Provider()) { e in
            GlanceEntryView(entry: e).widgetURL(URL(string: "forus://chat")).containerBackground(Color.canvas, for: .widget)
        }
        .configurationDisplayName("우리").description("며칠째인지, 마지막 말, 다음 약속을 보여 줘요.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

struct Moment: TimelineEntry { var date: Date, glance: Glance? }

struct Provider: TimelineProvider {
    private static let sample = Glance(partner: "민호", me: .apricot, you: .lilac, start: Calendar.current.date(byAdding: .day, value: -284, to: .now)!, last: .init(text: "집 도착했어. 잘 자", at: .now))
    func placeholder(in _: Context) -> Moment { Moment(date: .now, glance: Self.sample) }
    func getSnapshot(in c: Context, completion: @escaping (Moment) -> Void) { completion(Moment(date: .now, glance: Glance.load() ?? (c.isPreview ? Self.sample : nil))) }
    func getTimeline(in _: Context, completion: @escaping (Timeline<Moment>) -> Void) {
        guard let g = Glance.load() else { completion(Timeline(entries: [Moment(date: .now, glance: nil)], policy: .never)); return } // 이어지면 앱이 다시 그리게 한다
        completion(Timeline(entries: g.moments(.now).map { Moment(date: $0, glance: g) }, policy: .atEnd))
    }
}

struct GlanceEntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: Moment
    var body: some View {
        if let g = entry.glance {
            switch family {
            case .systemMedium: GlanceMedium(glance: g, now: entry.date)
            case .accessoryRectangular: GlanceLock(glance: g, now: entry.date)
            default: GlanceSmall(glance: g, now: entry.date)
            }
        } else if family == .accessoryRectangular { Text("앱을 열어 연결해 주세요").type(13.5, .semibold) } else { GlanceEmpty() }
    }
}
