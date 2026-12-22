import SwiftUI
import VPSButlerCore
import WidgetKit

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: Date(), snapshot: WidgetSnapshot(
            locked: false,
            serverCount: 3,
            monthlyCNY: 253.87,
            dueSoon: [
                WidgetDueItem(id: UUID(), name: "东京边缘节点", renewalDate: Domain.todayString()),
            ]
        ))
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(SnapshotEntry(date: Date(), snapshot: WidgetSnapshotStore.read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let entry = SnapshotEntry(date: Date(), snapshot: WidgetSnapshotStore.read())
        let next = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date().addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct VPSButlerWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                if snapshot.locked {
                    lockedView
                } else {
                    content(snapshot)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("VPS 管家")
                        .font(.headline)
                    Text("打开应用后会同步到期和开销。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
        .padding(4)
        .widgetURL(URL(string: "vpsbutler://open"))
    }

    private var lockedView: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("VPS 管家")
                .font(.headline)
            Text("已开启锁定，小组件不显示服务器资料。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func content(_ snapshot: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("VPS 管家")
                    .font(.headline)
                Spacer()
                Text("\(snapshot.serverCount) 台")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text("本月 ¥ \(Domain.money(snapshot.monthlyCNY))")
                .font(family == .systemSmall ? .title3.weight(.semibold) : .title2.weight(.semibold))
                .monospacedDigit()
            if family != .systemSmall {
                if snapshot.dueSoon.isEmpty {
                    Text("没有已设置到期日的服务器。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(snapshot.dueSoon.prefix(family == .systemLarge ? 6 : 3)) { item in
                        HStack {
                            Text(item.name)
                                .lineLimit(1)
                            Spacer()
                            Text(dueText(item))
                                .foregroundStyle(dueColor(item))
                                .monospacedDigit()
                        }
                        .font(.caption)
                    }
                }
            } else if let first = snapshot.dueSoon.first {
                Text("\(first.name) · \(dueText(first))")
                    .font(.caption)
                    .foregroundStyle(dueColor(first))
                    .lineLimit(2)
            } else {
                Text("暂无到期提醒")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func dueText(_ item: WidgetDueItem) -> String {
        let days = Domain.parseDate(item.renewalDate).map { Domain.daysUntil($0) }
        return Domain.dueLabel(days: days, server: ServerRecord(name: item.name, renewalDate: item.renewalDate))
    }

    private func dueColor(_ item: WidgetDueItem) -> Color {
        guard let date = Domain.parseDate(item.renewalDate) else { return .secondary }
        let days = Domain.daysUntil(date)
        if days < 0 { return .red }
        if days <= 7 { return .orange }
        return .secondary
    }
}

struct VPSButlerStatusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "local.vpsbutler.widget.status", provider: SnapshotProvider()) { entry in
            VPSButlerWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    Color(nsColor: .windowBackgroundColor)
                }
        }
        .configurationDisplayName("VPS 管家")
        .description("显示本月开销和即将到期的服务器。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct VPSButlerWidgetBundle: WidgetBundle {
    var body: some Widget {
        VPSButlerStatusWidget()
    }
}
