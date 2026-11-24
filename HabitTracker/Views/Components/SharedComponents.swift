import SwiftUI
import SwiftData

// MARK: - Icon Circle

struct IconCircle: View {
    let iconName: String?
    var emoji: String? = nil
    let color: Color
    var size: CGFloat = 48
    var isCompleted: Bool = false
    
    var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(isCompleted ? 1 : 0.15))
                .frame(width: size, height: size)
            if isCompleted {
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.375, weight: .bold))
                    .foregroundStyle(.white)
            } else if let emoji, !emoji.isEmpty {
                Text(emoji).font(.system(size: size * 0.5))
            } else if let iconName {
                Image(systemName: iconName)
                    .font(.system(size: size * 0.42))
                    .foregroundStyle(color)
            }
        }
    }
}

// MARK: - Progress Ring

/// Today's progress ring.
///
/// The center shows the next habit's emoji (or initial) while in progress, and a gold checkmark
/// that draws itself in on a perfect day. The numbers live in the text beside the ring.
struct ProgressRing: View {
    let progress: Double
    let count: Int
    let total: Int
    var size: CGFloat = 56
    /// The next habit's emoji or initial.
    var upNext: String? = nil

    private var isComplete: Bool { progress >= 1 }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.systemGray5, lineWidth: 6)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(isComplete ? Color.rewardGold : Color.brandPurple, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.5), value: progress)
            center
        }
        .frame(width: size, height: size)
        .animation(.smooth(duration: 0.35), value: upNext)
        .animation(.smooth(duration: 0.35), value: isComplete)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Today's progress")
        .accessibilityValue("\(count) of \(total) habits completed")
    }

    @ViewBuilder
    private var center: some View {
        if isComplete {
            completionCheck
        } else if let upNext {
            Text(upNext)
                .font(.system(size: size * 0.4, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.brandPurple)
                .id(upNext)
                .transition(.blurReplace)
        }
    }

    @ViewBuilder
    private var completionCheck: some View {
        let check = Image(systemName: "checkmark")
            .font(.system(size: size * 0.36, weight: .bold))
            .foregroundStyle(Color.rewardGold)
        if #available(iOS 26.0, macOS 26.0, *) {
            check.transition(.symbolEffect(.drawOn))
        } else {
            check.transition(.scale(scale: 0.6).combined(with: .opacity))
        }
    }
}

// MARK: - Tally Marks

/// Renders a streak count as hand-drawn tally marks in the gold reward color.
/// Groups of 5 (four verticals + diagonal), loose lines for the remainder.
/// Above 20: one group glyph, a "×N" multiplier, then the remainder lines.
struct TallyMarks: View {
    let count: Int
    var lineHeight: CGFloat = 12

    private static let mw: CGFloat = 1.5
    private static let ms: CGFloat = 3.5
    private static let gg: CGFloat = 4

    private var groups: Int { count / 5 }
    private var remainder: Int { count % 5 }
    private var compact: Bool { count > 20 }

    var body: some View {
        HStack(spacing: compact ? 2 : Self.gg) {
            if compact {
                groupCanvas
                Text("×\(groups)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Color.rewardGold)
                if remainder > 0 { marksCanvas(remainder) }
            } else {
                ForEach(0..<groups, id: \.self) { _ in groupCanvas }
                if remainder > 0 { marksCanvas(remainder) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count) day streak")
    }

    private var groupCanvas: some View {
        let mw = Self.mw, ms = Self.ms, lh = lineHeight, gold = Color.rewardGold
        return Canvas { ctx, size in
            let h = size.height
            for i in 0..<4 {
                var p = Path()
                p.move(to: CGPoint(x: CGFloat(i) * ms + mw / 2, y: 0))
                p.addLine(to: CGPoint(x: CGFloat(i) * ms + mw / 2, y: h))
                ctx.stroke(p, with: .color(gold), style: StrokeStyle(lineWidth: mw, lineCap: .round))
            }
            var d = Path()
            d.move(to: CGPoint(x: -1, y: h))
            d.addLine(to: CGPoint(x: 3 * ms + mw + 1, y: 0))
            ctx.stroke(d, with: .color(gold), style: StrokeStyle(lineWidth: mw, lineCap: .round))
        }
        .frame(width: 3 * ms + mw, height: lh)
    }

    private func marksCanvas(_ n: Int) -> some View {
        let mw = Self.mw, ms = Self.ms, lh = lineHeight, gold = Color.rewardGold
        return Canvas { ctx, size in
            let h = size.height
            for i in 0..<n {
                var p = Path()
                p.move(to: CGPoint(x: CGFloat(i) * ms + mw / 2, y: 0))
                p.addLine(to: CGPoint(x: CGFloat(i) * ms + mw / 2, y: h))
                ctx.stroke(p, with: .color(gold), style: StrokeStyle(lineWidth: mw, lineCap: .round))
            }
        }
        .frame(width: n == 1 ? mw : CGFloat(n - 1) * ms + mw, height: lh)
    }
}

// MARK: - Streak Label

/// Tally marks + a compact day count so the visual is unambiguous.
struct StreakLabel: View {
    let days: Int

    var body: some View {
        HStack(spacing: 5) {
            TallyMarks(count: days)
            Text("\(days)d")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Habit Details Sheet (read-only, all edit fields)

@available(iOS 17.0, macOS 14.0, *)
struct HabitDetailsSheetView: View {
    @Bindable var habit: Habit
    var onDismiss: () -> Void = {}
    var onEdit: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil
    @State private var showingDeleteAlert = false
    private let config = LayoutConfig.current

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: config.spacingXL) {
                    headerCard
                    if habit.habitDescription.flatMap({ !$0.isEmpty }) == true {
                        sectionCard(title: "Note", systemImage: "text.alignleft") {
                            Text(habit.habitDescription ?? "")
                                .font(.body)
                                .lineSpacing(6)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    sectionCard(title: "Schedule", systemImage: "calendar") {
                        VStack(alignment: .leading, spacing: config.spacingS) {
                            Text(habit.frequency == .daily ? "Daily" : "Weekly")
                                .font(.body.weight(.medium))
                            if habit.frequency == .weekly && !habit.activeDays.isEmpty {
                                Text(habit.activeDays.sorted(by: { $0.rawValue < $1.rawValue }).map(\.fullName).joined(separator: ", "))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if !habit.reminderTimes.isEmpty || habit.reminderIntervalMinutes > 0 {
                        sectionCard(title: "Reminders", systemImage: "bell") {
                            VStack(alignment: .leading, spacing: config.spacingM) {
                                if habit.reminderIntervalMinutes > 0 {
                                    // Repeating reminder with interval
                                    VStack(alignment: .leading, spacing: config.spacingS) {
                                        if let schedule = habit.scheduleDescription {
                                            HStack {
                                                Image(systemName: "repeat")
                                                    .font(.subheadline)
                                                    .foregroundStyle(.secondary)
                                                Text(schedule)
                                                    .font(.body.weight(.medium))
                                            }
                                        }
                                        if let firstName = habit.reminderNames.first, !firstName.isEmpty {
                                            Text(firstName)
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                } else {
                                    // Individual reminder times
                                    ForEach(Array(habit.reminderTimes.enumerated()), id: \.offset) { index, time in
                                        HStack {
                                            Text((index < habit.reminderNames.count && !habit.reminderNames[index].isEmpty) ? habit.reminderNames[index] : "Reminder")
                                                .font(.subheadline.weight(.medium))
                                            Spacer()
                                            Text(time, format: .dateTime.hour().minute())
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    if let streak = habit.streakIfStarted {
                        sectionCard(title: "Streaks", systemImage: "bolt.fill") {
                            VStack(spacing: config.spacingL) {
                                HStack(spacing: config.spacingM) {
                                    streakStatBox(
                                        value: streak.currentStreak,
                                        label: "Current",
                                        icon: "bolt.fill",
                                        iconColor: streak.currentStreak > 0 ? Color.rewardGold : .secondary
                                    )
                                    streakStatBox(
                                        value: streak.longestStreak,
                                        label: "Best",
                                        icon: "trophy.fill",
                                        iconColor: streak.longestStreak > 1 ? Color.rewardGold : .secondary
                                    )
                                }
                                if let start = streak.streakStartDate, streak.currentStreak > 0 {
                                    HStack {
                                        Image(systemName: "calendar")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Text("Started \(start.formatted(date: .abbreviated, time: .omitted))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        if let last = streak.lastCompletedDate {
                                            Text("Last: \(last.formatted(date: .abbreviated, time: .omitted))")
                                                .font(.caption)
                                                .foregroundStyle(.tertiary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    sectionCard(title: "Activity", systemImage: "chart.bar.fill") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            ContributionGraphView(habit: habit, weeks: 26)
                        }
                    }
                }
                .padding(config.spacingXL)
            }
            .background(Color.appGroupedBackground)
            .navigationTitle(habit.name)
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done", action: onDismiss)
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    if let edit = onEdit {
                        Button("Edit", action: edit)
                    }
                    if onDelete != nil {
                        Button(role: .destructive) { showingDeleteAlert = true } label: {
                            Image(systemName: "trash")
                        }
                    }
                }
            }
            .alert("Delete \"\(habit.name)\"?", isPresented: $showingDeleteAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    onDelete?()
                    onDismiss()
                }
            } message: {
                Text("All history for this habit will be deleted.")
            }
        }
    }

    private var headerCard: some View {
        HStack(spacing: config.cornerRadiusMedium + 2) {
            if let emoji = habit.emoji, !emoji.isEmpty {
                Text(emoji).font(.system(size: config.iconSizeButton + 4))
            } else {
                Circle()
                    .fill(habit.displayColor.opacity(0.2))
                    .frame(width: config.iconSizeButton + 8, height: config.iconSizeButton + 8)
                    .overlay(
                        Image(systemName: habit.iconName ?? "circle.fill")
                            .font(.title2)
                            .foregroundStyle(habit.displayColor)
                    )
            }
            VStack(alignment: .leading, spacing: config.spacingXS) {
                Text(habit.name)
                    .font(.title2.weight(.semibold))
                Text(habit.color.rawValue.capitalized)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(config.spacingL)
        .background(Color.secondarySystemGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: config.cornerRadiusMedium))
    }

    private func streakStatBox(value: Int, label: String, icon: String, iconColor: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(iconColor)
            Text("\(value)")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text(value == 1 ? "day" : "days")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
            Text(label.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
                .tracking(0.5)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, config.spacingL)
        .background(Color.systemGray6)
        .clipShape(RoundedRectangle(cornerRadius: config.cornerRadiusMedium))
    }

    private func sectionCard<Content: View>(title: String, systemImage: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: config.spacingM) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
        }
        .padding(config.spacingL)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondarySystemGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: config.cornerRadiusMedium))
    }
}

// MARK: - Habit Sheet Modifier (details + edit)

extension View {
    @ViewBuilder
    func habitSheets(details: Binding<Habit?>, editing: Binding<Habit?>) -> some View {
        self
            .sheet(item: details) { habit in
                HabitDetailsSheetView(
                    habit: habit,
                    onDismiss: { details.wrappedValue = nil },
                    onEdit: {
                        details.wrappedValue = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            editing.wrappedValue = habit
                        }
                    },
                    onDelete: { HabitStore.shared.deleteHabit(habit) }
                )
            }
            .sheet(item: editing) { habit in
                AddEditHabitView(habit: habit)
            }
    }
}

// MARK: - Calendar Empty State

struct CalendarEmptyState: View {
    let icon: String
    let title: String
    let message: String

    private let config = LayoutConfig.current

    var body: some View {
        VStack(spacing: config.cardRowPaddingVertical) {
            Image(systemName: icon)
                .font(.system(size: config.iconSizeButton - 4))
                .foregroundStyle(.secondary.opacity(0.7))
            Text(title)
                .font(.headline)
                .foregroundStyle(.secondary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary.opacity(0.8))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, config.spacingXXL + 4)
        .padding(.horizontal, config.horizontalPadding)
    }
}

// MARK: - Skip reason sheet (shared)

struct SkipReasonSheetItem: Identifiable {
    let habit: Habit
    let date: Date
    var id: String { "\(habit.id.uuidString)-\(date.timeIntervalSince1970)" }
}

struct SkipReasonSheetView: View {
    let habit: Habit
    let date: Date
    var onDismiss: () -> Void
    @State private var reasonText = ""
    @Environment(\.dismiss) private var dismiss
    @FocusState private var reasonFocused: Bool
    private let config = LayoutConfig.current

    private var dateLabel: String {
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: config.spacingXL) {
                    HStack(spacing: config.spacingM) {
                        if let emoji = habit.emoji, !emoji.isEmpty {
                            Text(emoji).font(.system(size: 36))
                        } else {
                            Image(systemName: habit.iconName ?? "circle.fill")
                                .font(.system(size: 32))
                                .foregroundStyle(habit.displayColor)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(habit.name)
                                .font(.title2.weight(.semibold))
                            Text(dateLabel)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, config.horizontalPadding)
                    .padding(.top, config.spacingS)

                    TextField("Why are you skipping? (optional)", text: $reasonText)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, config.spacingL)
                        .padding(.vertical, config.cardPadding)
                        .background(Color.secondarySystemGroupedBackground)
                        .clipShape(RoundedRectangle(cornerRadius: config.cornerRadiusMedium))
                        .focused($reasonFocused)
                        .padding(.horizontal, config.horizontalPadding)

                    HStack(spacing: config.spacingS) {
                        Image(systemName: "bolt.fill")
                            .font(.caption)
                            .foregroundStyle(Color.rewardGold)
                        Text("Skipping doesn’t break your streak. Your progress is preserved.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, config.horizontalPadding)
                }
                .padding(.bottom, config.spacingXXL)

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.appGroupedBackground)
            .navigationTitle("Skip day")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss(); onDismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Skip") {
                        HabitStore.shared.skipDay(for: habit, on: date, reason: reasonText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : reasonText.trimmingCharacters(in: .whitespacesAndNewlines))
                        dismiss()
                        onDismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}

// MARK: - Habit Row Actions (shared Menu / contextMenu content)

struct HabitRowActions: View {
    var onToggle: (() -> Void)? = nil
    var isCompletedOnDate: Bool = false
    var showSkipUnskip: Bool = false
    var isSkippedOnDate: Bool = false
    var onUnskip: (() -> Void)? = nil
    var onSkipWithReason: (() -> Void)? = nil
    var onEdit: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil

    var body: some View {
        if let toggle = onToggle {
            Button(action: toggle) {
                Label(isCompletedOnDate ? "Mark as not done" : "Mark as done",
                      systemImage: isCompletedOnDate ? "circle" : "checkmark.circle.fill")
            }
        }
        if showSkipUnskip {
            if isSkippedOnDate {
                Button(action: { onUnskip?() }) { Label("Unskip today", systemImage: "arrow.uturn.backward") }
            } else if onSkipWithReason != nil {
                Button(action: { onSkipWithReason?() }) { Label("Skip today", systemImage: "pause.circle") }
            }
        }
        if onEdit != nil {
            Button(action: { onEdit?() }) { Label("Edit", systemImage: "pencil") }
        }
        if onDelete != nil {
            Button(role: .destructive, action: { onDelete?() }) { Label("Delete", systemImage: "trash") }
        }
    }
}
