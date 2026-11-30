import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Toggle intent

struct ToggleHabitIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Habit"
    static let description = IntentDescription("Mark a habit complete or incomplete.")

    @Parameter(title: "Habit ID")
    var habitID: String

    init() { habitID = "" }
    init(habitID: String) { self.habitID = habitID }

    func perform() async throws -> some IntentResult {
        WidgetDataStore.appendPendingToggle(habitID: habitID)
        var habits = WidgetDataStore.readHabits()
        if let idx = habits.firstIndex(where: { $0.id == habitID }) {
            let h = habits[idx]
            let newCount: Int
            let newCompleted: Bool
            if h.expectedCount > 1 {
                // Repeating habit: one tap = one check-in, wraps back to 0 at the goal.
                if h.completionCount >= h.expectedCount {
                    newCount = 0
                    newCompleted = false
                } else {
                    newCount = h.completionCount + 1
                    newCompleted = true
                }
            } else {
                newCompleted = !h.isCompleted
                newCount = newCompleted ? 1 : 0
            }
            habits[idx] = WidgetHabit(
                id: h.id, name: h.name, emoji: h.emoji, colorName: h.colorName,
                isCompleted: newCompleted, isSkipped: h.isSkipped,
                completionCount: newCount, expectedCount: h.expectedCount
            )
            WidgetDataStore.writeHabits(habits)
            let completed = habits.filter { $0.isCompleted }.count
            WidgetDataStore.write(completedCount: completed, totalCount: habits.count)
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

// MARK: - Entry

struct WidgetEntry: TimelineEntry {
    let date: Date
    let completedCount: Int
    let totalCount: Int
    let habits: [WidgetHabit]

    var progress: Double { totalCount > 0 ? Double(completedCount) / Double(totalCount) : 0 }
    var isPerfect: Bool { totalCount > 0 && completedCount >= totalCount }
}

// MARK: - Provider

struct HabitTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> WidgetEntry {
        let sample = [
            WidgetHabit(id: "1", name: "Morning run", emoji: "🏃", colorName: "green", isCompleted: true, isSkipped: false, completionCount: 1, expectedCount: 1),
            WidgetHabit(id: "2", name: "Read", emoji: "📚", colorName: "blue", isCompleted: false, isSkipped: false, completionCount: 0, expectedCount: 1),
            WidgetHabit(id: "3", name: "Meditate", emoji: "🧘", colorName: "teal", isCompleted: false, isSkipped: false, completionCount: 0, expectedCount: 1),
        ]
        return WidgetEntry(date: .now, completedCount: 1, totalCount: 3, habits: sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (WidgetEntry) -> Void) {
        let (c, t) = WidgetDataStore.read()
        let habits = WidgetDataStore.readHabits()
        completion(WidgetEntry(date: .now, completedCount: c, totalCount: t, habits: habits))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WidgetEntry>) -> Void) {
        let (c, t) = WidgetDataStore.read()
        let habits = WidgetDataStore.readHabits()
        let entry = WidgetEntry(date: .now, completedCount: c, totalCount: t, habits: habits)
        let midnight = Calendar.current.startOfDay(for: .now).addingTimeInterval(86400)
        completion(Timeline(entries: [entry], policy: .after(midnight)))
    }
}

// MARK: - Colors

private let goldColor = Color(red: 0.969, green: 0.776, blue: 0.173)
/// Brand violet from the extension's own asset catalog (light and dark). Named explicitly
/// because `.accentColor` in a widget falls back to system blue.
private let brandViolet = Color("AccentColor")

private func habitColor(for colorName: String) -> Color {
    switch colorName {
    case "red": return .red
    case "orange": return .orange
    case "yellow": return .yellow
    case "green": return .green
    case "teal": return .teal
    case "blue": return .blue
    case "purple": return .purple
    case "pink": return .pink
    case "indigo": return .indigo
    case "brown": return .brown
    default: return brandViolet
    }
}

// MARK: - Small widget view

struct SmallWidgetView: View {
    let entry: WidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: entry.isPerfect ? "checkmark.circle.fill" : "circle.dotted")
                    .foregroundStyle(entry.isPerfect ? goldColor : brandViolet)
                    .font(.system(size: 12, weight: .semibold))
                Text("Today")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if entry.totalCount > 0 {
                    Text("\(entry.completedCount)/\(entry.totalCount)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(entry.isPerfect ? goldColor : .primary)
                        .monospacedDigit()
                }
            }

            if entry.habits.isEmpty {
                Spacer()
                Text("No habits")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                let visible = Array(entry.habits.prefix(6))
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3),
                    spacing: 6
                ) {
                    ForEach(visible, id: \.id) { habit in
                        Button(intent: ToggleHabitIntent(habitID: habit.id)) {
                            SmallHabitCircle(habit: habit)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(habit.name), \(habit.isCompleted ? "completed" : "not completed")")
                        .accessibilityHint("Double tap to toggle")
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(12)
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct SmallHabitCircle: View {
    let habit: WidgetHabit

    var body: some View {
        GeometryReader { geo in
            // Symbols scale with the circle, so they stay readable at any widget size.
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                Circle()
                    .fill(habit.isCompleted
                          ? habitColor(for: habit.colorName)
                          : Color.secondary.opacity(0.15))
                if habit.isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: side * 0.4, weight: .bold))
                        .foregroundStyle(.white)
                } else if let emoji = habit.emoji, !emoji.isEmpty {
                    Text(emoji).font(.system(size: side * 0.52))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - Medium widget view

struct MediumWidgetView: View {
    let entry: WidgetEntry

    private var visibleHabits: [WidgetHabit] {
        Array(entry.habits.prefix(4))
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Today")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                (Text("\(entry.completedCount)")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(entry.isPerfect ? goldColor : .primary)
                 + Text("/\(entry.totalCount)")
                    .font(.system(size: 20, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary))
                ProgressView(value: entry.progress)
                    .tint(entry.isPerfect ? goldColor : brandViolet)
                    .frame(maxWidth: 80)
            }
            .frame(maxWidth: 90)

            Divider()

            VStack(alignment: .leading, spacing: 0) {
                if visibleHabits.isEmpty {
                    Text("Add habits in the app")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                } else {
                    ForEach(visibleHabits, id: \.id) { habit in
                        Button(intent: ToggleHabitIntent(habitID: habit.id)) {
                            HabitRowView(habit: habit, size: .init(rowCount: visibleHabits.count))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(habit.name), \(habit.isCompleted ? "completed" : "not completed")")
                        .accessibilityHint("Double tap to toggle")
                        if habit.id != visibleHabits.last?.id {
                            Divider().padding(.leading, HabitRowView.Size(rowCount: visibleHabits.count).circle + 10)
                        }
                    }
                }
                if entry.habits.count > 4 {
                    Text("+\(entry.habits.count - 4) more")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .padding()
        // Follow the user's text size, but stop before rows stop fitting.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

// MARK: - Large widget view

struct LargeWidgetView: View {
    let entry: WidgetEntry

    private var visibleHabits: [WidgetHabit] {
        Array(entry.habits.prefix(8))
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Today")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                (Text("\(entry.completedCount)")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(entry.isPerfect ? goldColor : .primary)
                 + Text("/\(entry.totalCount)")
                    .font(.system(size: 20, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary))
                ProgressView(value: entry.progress)
                    .tint(entry.isPerfect ? goldColor : brandViolet)
                    .frame(maxWidth: 80)
            }
            .frame(maxWidth: 90)

            Divider()

            VStack(alignment: .leading, spacing: 0) {
                if visibleHabits.isEmpty {
                    Text("Add habits in the app")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                } else {
                    ForEach(visibleHabits, id: \.id) { habit in
                        Button(intent: ToggleHabitIntent(habitID: habit.id)) {
                            HabitRowView(habit: habit, size: .init(rowCount: visibleHabits.count))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(habit.name), \(habit.isCompleted ? "completed" : "not completed")")
                        .accessibilityHint("Double tap to toggle")
                        if habit.id != visibleHabits.last?.id {
                            Divider().padding(.leading, HabitRowView.Size(rowCount: visibleHabits.count).circle + 10)
                        }
                    }
                }
                if entry.habits.count > 8 {
                    Text("+\(entry.habits.count - 8) more")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .padding()
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct HabitRowView: View {
    /// Fewer habits get bigger rows, so a widget with two habits isn't mostly empty.
    struct Size {
        let circle: CGFloat
        let emoji: CGFloat
        let font: Font
        let padding: CGFloat

        init(rowCount: Int) {
            switch rowCount {
            case ...2:  circle = 32; emoji = 18; font = .body; padding = 8
            case 3:     circle = 28; emoji = 16; font = .callout; padding = 6
            case 4:     circle = 24; emoji = 14; font = .subheadline; padding = 4
            case 5...6: circle = 22; emoji = 13; font = .caption; padding = 3
            default:    circle = 20; emoji = 12; font = .caption2; padding = 2
            }
        }
    }

    let habit: WidgetHabit
    var size = Size(rowCount: 4)

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .stroke(habit.isCompleted ? habitColor(for: habit.colorName) : Color.secondary.opacity(0.3), lineWidth: 1.5)
                    .frame(width: size.circle, height: size.circle)
                if habit.isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: size.circle * 0.42, weight: .bold))
                        .foregroundStyle(habitColor(for: habit.colorName))
                } else if let emoji = habit.emoji, !emoji.isEmpty {
                    Text(emoji).font(.system(size: size.emoji))
                }
            }
            Text(habit.name)
                .font(size.font.weight(habit.isCompleted ? .regular : .medium))
                .foregroundStyle(habit.isCompleted ? .secondary : .primary)
                .strikethrough(habit.isCompleted)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .padding(.vertical, size.padding)
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
    }
}

// MARK: - Lock screen views

struct AccessoryCircularView: View {
    let entry: WidgetEntry

    var body: some View {
        ZStack {
            if entry.totalCount > 0 {
                Circle()
                    .stroke(Color.secondary.opacity(0.3), lineWidth: 3)
                Circle()
                    .trim(from: 0, to: entry.progress)
                    .stroke(entry.isPerfect ? goldColor : brandViolet, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            if entry.isPerfect {
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .bold))
            } else {
                VStack(spacing: 0) {
                    Text("\(entry.completedCount)")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    if entry.totalCount > 0 {
                        Text("/\(entry.totalCount)")
                            .font(.system(size: 9, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .containerBackground(.clear, for: .widget)
        .accessibilityLabel("\(entry.completedCount) of \(entry.totalCount) habits done")
    }
}

struct AccessoryRectangularView: View {
    let entry: WidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: entry.isPerfect ? "checkmark.circle.fill" : "chart.bar.fill")
                    .font(.system(size: 11))
                Text(entry.isPerfect ? "All done!" : "\(entry.completedCount)/\(entry.totalCount) habits")
                    .font(.headline)
                    .minimumScaleFactor(0.8)
            }
            HStack(spacing: 6) {
                ForEach(entry.habits.prefix(5), id: \.id) { habit in
                    Button(intent: ToggleHabitIntent(habitID: habit.id)) {
                        AccessoryHabitCircle(habit: habit)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(habit.name), \(habit.isCompleted ? "completed" : "not completed")")
                    .accessibilityHint("Double tap to toggle")
                }
            }
        }
        .containerBackground(.clear, for: .widget)
        .accessibilityElement(children: .contain)
    }
}

struct AccessoryHabitCircle: View {
    let habit: WidgetHabit

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(
                    habit.isCompleted ? Color.primary : Color.secondary.opacity(0.5),
                    lineWidth: 1.5
                )
                .frame(width: 22, height: 22)
            if habit.isCompleted {
                Image(systemName: "checkmark")
                    .font(.system(size: 8, weight: .bold))
            } else if let emoji = habit.emoji, !emoji.isEmpty {
                Text(emoji).font(.system(size: 11))
            }
        }
    }
}

struct AccessoryInlineView: View {
    let entry: WidgetEntry

    var body: some View {
        if entry.isPerfect {
            Label("All \(entry.totalCount) habits done", systemImage: "checkmark.circle.fill")
        } else if entry.totalCount == 0 {
            Label("No habits today", systemImage: "circle.dotted")
        } else {
            Label("\(entry.completedCount)/\(entry.totalCount) habits done", systemImage: "chart.bar.fill")
        }
    }
}

// MARK: - Entry view (reads widgetFamily as a View, not as a Widget)

/// WidgetKit injects @Environment(\.widgetFamily) into Views, not into Widget structs.
/// Reading it on the Widget struct always yields the default (.systemSmall), causing the
/// wrong layout to render. This View reads the value correctly at render time.
struct WidgetEntryView: View {
    let entry: WidgetEntry
    @Environment(\.widgetFamily) private var widgetFamily

    var body: some View {
        switch widgetFamily {
        case .systemMedium:         MediumWidgetView(entry: entry)
        case .systemLarge:          LargeWidgetView(entry: entry)
        case .accessoryCircular:    AccessoryCircularView(entry: entry)
        case .accessoryRectangular: AccessoryRectangularView(entry: entry)
        case .accessoryInline:      AccessoryInlineView(entry: entry)
        default:                    SmallWidgetView(entry: entry)
        }
    }
}

// MARK: - Widget

struct HabitTrackerWidgetExtension: Widget {
    let kind = "HabitTrackerWidgetExtension"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HabitTimelineProvider()) { entry in
            WidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Habit: Grab It")
        .description("Today's habit progress at a glance.")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryCircular, .accessoryRectangular, .accessoryInline
        ])
        .contentMarginsDisabled()
    }
}
