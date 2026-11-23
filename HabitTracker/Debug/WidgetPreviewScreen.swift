#if DEBUG && canImport(UIKit)
import SwiftUI

// MARK: - Widget preview screen for marketing screenshots
//
// Renders a faithful iOS home-screen mockup with the small and medium
// widgets side by side. Activated by `-demoWidgetPreview` launch arg.
// Stripped entirely from release builds by #if DEBUG.

struct WidgetPreviewScreen: View {
    private let gold = Color(red: 0.969, green: 0.776, blue: 0.173)

    // Hardcoded demo data matching MarketingDemoSeeder: Journal + Practice Instrument done today.
    private var entry: PreviewEntry {
        let habits: [WidgetHabit] = [
            WidgetHabit(id: "1", name: "Drink Water", emoji: "💧", colorName: "teal",
                        isCompleted: false, isSkipped: false, completionCount: 3, expectedCount: 7),
            WidgetHabit(id: "2", name: "Exercise", emoji: "🏃", colorName: "orange",
                        isCompleted: false, isSkipped: false, completionCount: 0, expectedCount: 1),
            WidgetHabit(id: "3", name: "Journal", emoji: "📓", colorName: "green",
                        isCompleted: true,  isSkipped: false, completionCount: 1, expectedCount: 1),
            WidgetHabit(id: "4", name: "Plan Tomorrow", emoji: "📋", colorName: "blue",
                        isCompleted: false, isSkipped: false, completionCount: 0, expectedCount: 1),
            WidgetHabit(id: "5", name: "Practice Instrument", emoji: "🎸", colorName: "orange",
                        isCompleted: true,  isSkipped: false, completionCount: 1, expectedCount: 1),
            WidgetHabit(id: "6", name: "Read a Book", emoji: "📚", colorName: "red",
                        isCompleted: false, isSkipped: false, completionCount: 0, expectedCount: 1),
        ]
        return PreviewEntry(completedCount: 2, totalCount: 6, habits: habits)
    }

    // All-done variant for the right-hand small widget preview.
    private var doneEntry: PreviewEntry {
        let habits: [WidgetHabit] = [
            WidgetHabit(id: "1", name: "Drink Water", emoji: "💧", colorName: "teal",
                        isCompleted: true, isSkipped: false, completionCount: 7, expectedCount: 7),
            WidgetHabit(id: "2", name: "Exercise", emoji: "🏃", colorName: "orange",
                        isCompleted: true, isSkipped: false, completionCount: 1, expectedCount: 1),
            WidgetHabit(id: "3", name: "Journal", emoji: "📓", colorName: "green",
                        isCompleted: true, isSkipped: false, completionCount: 1, expectedCount: 1),
            WidgetHabit(id: "4", name: "Plan Tomorrow", emoji: "📋", colorName: "blue",
                        isCompleted: true, isSkipped: false, completionCount: 1, expectedCount: 1),
            WidgetHabit(id: "5", name: "Practice Instrument", emoji: "🎸", colorName: "orange",
                        isCompleted: true, isSkipped: false, completionCount: 1, expectedCount: 1),
            WidgetHabit(id: "6", name: "Read a Book", emoji: "📚", colorName: "red",
                        isCompleted: true, isSkipped: false, completionCount: 1, expectedCount: 1),
        ]
        return PreviewEntry(completedCount: 6, totalCount: 6, habits: habits)
    }

    var body: some View {
        ZStack {
            // iOS-style wallpaper gradient
            LinearGradient(
                colors: [Color(red: 0.05, green: 0.05, blue: 0.25),
                         Color(red: 0.12, green: 0.08, blue: 0.40)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                // Status bar spacer
                Spacer().frame(height: 56)

                // Fake top icon row
                AppIconRow(icons: [
                    ("camera.fill", .gray),
                    ("envelope.fill", .blue),
                    ("phone.fill", .green),
                    ("safari.fill", Color(red: 0.0, green: 0.5, blue: 1.0))
                ])
                .padding(.horizontal, 24)
                .padding(.bottom, 20)

                // Widget row: in-progress on left, all-done on right
                HStack(alignment: .top, spacing: 16) {
                    PreviewSmallWidget(entry: entry)
                        .frame(width: 160, height: 160)
                    PreviewSmallWidget(entry: doneEntry)
                        .frame(width: 160, height: 160)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)

                // Medium widget
                PreviewMediumWidget(entry: entry)
                    .frame(height: 160)
                    .padding(.horizontal, 24)

                // Lock screen accessory preview
                VStack(spacing: 8) {
                    HStack(spacing: 10) {
                        PreviewAccessoryCircular(entry: entry)
                            .frame(width: 44, height: 44)
                        PreviewAccessoryRectangular(entry: entry)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                    .padding(12)
                    .background(.black.opacity(0.5), in: RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal, 24)
                }
                .padding(.top, 16)

                Spacer()

                // Dock
                HStack(spacing: 28) {
                    DockIcon(systemName: "house.fill", color: .purple)
                    DockIcon(systemName: "calendar", color: .red)
                    DockIcon(systemName: "message.fill", color: .green)
                    DockIcon(systemName: "music.note", color: .orange)
                }
                .padding(.horizontal, 36)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28))
                .padding(.horizontal, 20)
                .padding(.bottom, 36)
            }
        }
        .statusBarHidden()
    }
}

// MARK: - Preview Entry (mirrors WidgetEntry without WidgetKit)

private struct PreviewEntry {
    let completedCount: Int
    let totalCount: Int
    let habits: [WidgetHabit]
    var progress: Double { totalCount > 0 ? Double(completedCount) / Double(totalCount) : 0 }
    var isPerfect: Bool { totalCount > 0 && completedCount >= totalCount }
}

// MARK: - Small widget (matches SmallWidgetView in the extension)

private struct PreviewSmallWidget: View {
    let entry: PreviewEntry
    private let gold = Color(red: 0.969, green: 0.776, blue: 0.173)
    private var isPerfect: Bool { entry.completedCount >= entry.totalCount && entry.totalCount > 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: isPerfect ? "checkmark.circle.fill" : "circle.dotted")
                    .foregroundStyle(isPerfect ? gold : Color.purple)
                    .font(.system(size: 12, weight: .semibold))
                Text("Today")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(entry.completedCount)/\(entry.totalCount)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isPerfect ? gold : .primary)
                    .monospacedDigit()
            }
            let visible = Array(entry.habits.prefix(6))
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3),
                spacing: 6
            ) {
                ForEach(visible, id: \.id) { habit in
                    PreviewHabitCircle(habit: habit)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
    }
}

private struct PreviewHabitCircle: View {
    let habit: WidgetHabit

    var body: some View {
        ZStack {
            Circle()
                .fill(habit.isCompleted
                      ? habitColor(habit.colorName)
                      : Color.secondary.opacity(0.15))
            if habit.isCompleted {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
            } else if let emoji = habit.emoji, !emoji.isEmpty {
                Text(emoji).font(.system(size: 15))
            }
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(1, contentMode: .fit)
    }

    private func habitColor(_ name: String) -> Color {
        switch name {
        case "red": return .red; case "orange": return .orange; case "yellow": return .yellow
        case "green": return .green; case "teal": return .teal; case "blue": return .blue
        case "purple": return .purple; case "pink": return .pink; case "indigo": return .indigo
        default: return .accentColor
        }
    }
}

// MARK: - Medium widget

private struct PreviewMediumWidget: View {
    let entry: PreviewEntry
    private let gold = Color(red: 0.969, green: 0.776, blue: 0.173)
    private var visibleHabits: [WidgetHabit] { Array(entry.habits.prefix(4)) }
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Today")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                (Text("\(entry.completedCount)")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                 + Text("/\(entry.totalCount)")
                    .font(.system(size: 18, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary))
                ProgressView(value: entry.progress)
                    .tint(Color.purple)
                    .frame(maxWidth: 80)
            }
            .frame(maxWidth: 80)
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                ForEach(visibleHabits, id: \.id) { habit in
                    HStack(spacing: 8) {
                        Circle()
                            .stroke(habitColor(habit.colorName).opacity(0.6), lineWidth: 1.5)
                            .frame(width: 18, height: 18)
                            .overlay(
                                habit.isCompleted ?
                                    Image(systemName: "checkmark").font(.system(size: 8, weight: .bold))
                                        .foregroundStyle(habitColor(habit.colorName)) : nil
                            )
                        Text(habit.name)
                            .font(.caption.weight(habit.isCompleted ? .regular : .medium))
                            .foregroundStyle(habit.isCompleted ? .secondary : .primary)
                            .strikethrough(habit.isCompleted)
                            .lineLimit(1)
                    }
                    .padding(.vertical, 5)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
    }
    private func habitColor(_ name: String) -> Color {
        switch name {
        case "red": return .red; case "orange": return .orange; case "yellow": return .yellow
        case "green": return .green; case "teal": return .teal; case "blue": return .blue
        case "purple": return .purple; case "pink": return .pink; case "indigo": return .indigo
        default: return .accentColor
        }
    }
}

// MARK: - Home screen chrome helpers

private struct AppIconRow: View {
    let icons: [(String, Color)]
    var body: some View {
        HStack(spacing: 0) {
            ForEach(icons.indices, id: \.self) { i in
                VStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(icons[i].1.opacity(0.85))
                        .frame(width: 60, height: 60)
                        .overlay(Image(systemName: icons[i].0)
                            .font(.system(size: 26)).foregroundStyle(.white))
                    Rectangle().fill(Color.clear).frame(height: 10)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct DockIcon: View {
    let systemName: String
    let color: Color
    var body: some View {
        RoundedRectangle(cornerRadius: 14)
            .fill(color.opacity(0.85))
            .frame(width: 56, height: 56)
            .overlay(Image(systemName: systemName)
                .font(.system(size: 24)).foregroundStyle(.white))
    }
}

// MARK: - Lock screen accessory previews (mirror widget extension views)

private struct PreviewAccessoryCircular: View {
    let entry: PreviewEntry
    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.3), lineWidth: 3)
            Circle()
                .trim(from: 0, to: entry.progress)
                .stroke(Color.white, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(entry.completedCount)/\(entry.totalCount)")
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundStyle(.white)
        }
    }
}

private struct PreviewAccessoryRectangular: View {
    let entry: PreviewEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: entry.isPerfect ? "checkmark.circle.fill" : "chart.bar.fill")
                    .font(.system(size: 11))
                Text(entry.isPerfect ? "All done!" : "\(entry.completedCount)/\(entry.totalCount) habits")
                    .font(.headline)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(.white)
            HStack(spacing: 6) {
                ForEach(entry.habits.prefix(5), id: \.id) { habit in
                    PreviewAccessoryCircleSmall(habit: habit)
                }
            }
        }
    }

    private var isPerfect: Bool { entry.completedCount >= entry.totalCount && entry.totalCount > 0 }
}

private struct PreviewAccessoryCircleSmall: View {
    let habit: WidgetHabit
    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(
                    habit.isCompleted ? Color.white : Color.white.opacity(0.4),
                    lineWidth: 1.5
                )
                .frame(width: 22, height: 22)
            if habit.isCompleted {
                Image(systemName: "checkmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.white)
            } else if let emoji = habit.emoji, !emoji.isEmpty {
                Text(emoji).font(.system(size: 11))
            }
        }
    }
}
#endif
