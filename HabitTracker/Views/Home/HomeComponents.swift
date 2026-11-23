import SwiftUI
import SwiftData
#if os(iOS)
import UIKit
#endif
#if os(macOS)
import AppKit
#endif

// MARK: - Home Empty State

/// Centered empty state with two actions.
struct HomeEmptyState: View {
    let icon: String
    let iconColor: Color
    let title: String
    let message: String
    let primaryButtonTitle: String
    let primaryButtonAction: () -> Void
    let secondaryButtonTitle: String
    let secondaryButtonAction: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 52, weight: .medium))
                .foregroundStyle(iconColor)
                .symbolRenderingMode(.hierarchical)
            VStack(spacing: 6) {
                Text(title)
                    .font(.title2.weight(.bold))
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            VStack(spacing: 10) {
                Button(action: primaryButtonAction) {
                    Label(primaryButtonTitle, systemImage: "plus")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                Button(action: secondaryButtonAction) {
                    Label(secondaryButtonTitle, systemImage: "square.grid.2x2")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .controlSize(.large)
            .padding(.top, 8)
        }
        .frame(maxWidth: 360)
        .padding(.horizontal, 24)
    }
}

// MARK: - Checklist Row

struct ChecklistRow: View {
    @Bindable var habit: Habit
    let date: Date
    private let config = LayoutConfig.current
    var onEdit: () -> Void
    var onDelete: () -> Void
    var onViewDescription: (() -> Void)? = nil
    var onUnskip: (() -> Void)? = nil
    var onSkipWithReason: (() -> Void)? = nil
    var onTapSkipReason: ((String) -> Void)? = nil

    private var isCompleted: Bool { habit.isDone(on: date) }
    private var isSkipped: Bool { habit.isSkipped(on: date) }
    private var skipReason: String? { habit.entry(for: date)?.skipReason }

    private var timeLabel: String? {
        if habit.reminderIntervalMinutes > 0 { return intervalLabel }
        if let first = habit.reminderTimes.first {
            return first.formatted(date: .omitted, time: .shortened)
        }
        if habit.frequency == .weekly, !habit.activeDays.isEmpty {
            let sorted = habit.activeDays.sorted { $0.rawValue < $1.rawValue }
            return sorted.map(\.shortName).joined(separator: ", ")
        }
        return nil
    }

    private var intervalLabel: String {
        let mins = habit.reminderIntervalMinutes
        if mins < 60 { return "Every \(mins) min" }
        if mins % 60 == 0 {
            let h = mins / 60
            return h == 1 ? "Every 1 hr" : "Every \(h) hrs"
        }
        return "Every \(mins / 60) hr \(mins % 60) min"
    }

    private var windowLabel: String? {
        guard habit.reminderIntervalMinutes > 0, let start = habit.reminderTimes.first else { return nil }
        let s = start.formatted(date: .omitted, time: .shortened)
        if let end = habit.reminderEndTime {
            return "\(s) → \(end.formatted(date: .omitted, time: .shortened))"
        }
        return "from \(s)"
    }

    private var isRepeating: Bool { habit.reminderIntervalMinutes > 0 }
    private var count: Int { habit.completionCount(on: date) }
    private var expected: Int { habit.expectedCompletions(on: date) }

    var body: some View {
        HStack(spacing: config.spacingM + 6) {
            // Emoji completion button (replaces circle checkbox)
            Button {
                withAnimation(.spring(duration: 0.25, bounce: 0.3)) {
                    if isRepeating {
                        HabitStore.shared.incrementCompletion(for: habit, on: date)
                    } else {
                        HabitStore.shared.toggleCompletion(for: habit, on: date)
                    }
                }
            } label: {
                completionButton
            }
            .buttonStyle(.plain)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
            .completionHaptic(isDone: isCompleted)

            Button {
                onViewDescription?()
            } label: {
                HStack(spacing: config.spacingM + 6) {
                    habitInfo
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Menu {
                HabitRowActions(
                    onViewDetails: { onViewDescription?() },
                    onEdit: onEdit,
                    onDelete: onDelete,
                    showSkipUnskip: true,
                    isSkippedOnDate: isSkipped,
                    onUnskip: onUnskip,
                    onSkipWithReason: onSkipWithReason,
                    onMarkAllComplete: isRepeating && !isCompleted ? {
                        withAnimation(.spring(duration: 0.25)) {
                            HabitStore.shared.markAllComplete(for: habit, on: date)
                        }
                    } : nil,
                    onResetCompletion: isRepeating && count > 0 ? {
                        withAnimation(.spring(duration: 0.25)) {
                            HabitStore.shared.resetCompletion(for: habit, on: date)
                        }
                    } : nil
                )
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: config.iconSizeRow + 2))
                    .foregroundStyle(.secondary)
            }
            .menuIndicator(.hidden)
            .tint(Color.brandPurple)
        }
        .padding(.horizontal, config.spacingL)
        .padding(.vertical, config.spacingL)
        .background(habit.displayColor.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: config.cardCornerRadius))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(habit.name), \(isSkipped ? "Skipped" : (isCompleted ? "Completed" : "Not completed"))")
        .accessibilityHint(isRepeating ? "Tap to record one completion, or use menu to mark all or reset" : (isCompleted ? "Double tap to uncheck" : "Double tap to mark complete"))
        .contextMenu {
            HabitRowActions(
                onViewDetails: { onViewDescription?() },
                onEdit: onEdit,
                onDelete: onDelete,
                showSkipUnskip: true,
                isSkippedOnDate: isSkipped,
                onUnskip: onUnskip,
                onSkipWithReason: onSkipWithReason,
                onMarkAllComplete: isRepeating && !isCompleted ? {
                    withAnimation(.spring(duration: 0.25)) {
                        HabitStore.shared.markAllComplete(for: habit, on: date)
                    }
                } : nil,
                onResetCompletion: isRepeating && count > 0 ? {
                    withAnimation(.spring(duration: 0.25)) {
                        HabitStore.shared.resetCompletion(for: habit, on: date)
                    }
                } : nil
            )
        }
        // Active on iOS/macOS 27+, where Home's scroll view is a swipe actions container.
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                withAnimation(.spring(duration: 0.25)) {
                    if isRepeating && !isCompleted {
                        HabitStore.shared.markAllComplete(for: habit, on: date)
                    } else {
                        HabitStore.shared.toggleCompletion(for: habit, on: date)
                    }
                }
            } label: {
                Label(isCompleted ? "Undo" : "Done", systemImage: isCompleted ? "arrow.uturn.backward" : "checkmark")
            }
            .tint(isCompleted ? .gray : .green)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if isSkipped {
                Button {
                    withAnimation { onUnskip?() }
                } label: {
                    Label("Unskip", systemImage: "arrow.uturn.backward")
                }
                .tint(.gray)
            } else if !isCompleted {
                Button {
                    withAnimation { HabitStore.shared.skipDay(for: habit, on: date) }
                } label: {
                    Label("Skip", systemImage: "forward")
                }
                .tint(.orange)
            }
        }
    }

    @ViewBuilder
    private var completionButton: some View {
        VStack(spacing: 3) {
            #if os(macOS)
            macCompletionIcon
            #else
            iOSCompletionIcon
            #endif

            if isRepeating && !isSkipped {
                Text("\(count)/\(expected)")
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .foregroundStyle(count > 0 ? habit.displayColor : .secondary)
                    .monospacedDigit()
                    .animation(.spring(duration: 0.2), value: count)
            }
        }
    }

    // macOS: filled circle, no stroke ring — emoji fills the space naturally
    @ViewBuilder
    private var macCompletionIcon: some View {
        ZStack {
            Circle()
                .fill(isSkipped ? Color.orange.opacity(0.15)
                      : isCompleted ? habit.displayColor.opacity(0.85)
                      : habit.displayColor.opacity(0.12))
            if isSkipped {
                Image(systemName: "pause.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.orange)
            } else if let emoji = habit.emoji, !emoji.isEmpty {
                Text(emoji)
                    .font(.system(size: config.checkboxSize * 0.72))
                    .opacity(isCompleted ? 1.0 : 0.45)
                    .scaleEffect(isCompleted ? 1.0 : 0.88)
                    .animation(.spring(duration: 0.25, bounce: 0.3), value: isCompleted)
            } else {
                Image(systemName: isCompleted ? "checkmark" : (habit.iconName ?? "circle.fill"))
                    .font(.system(size: config.checkboxSize * 0.45, weight: .bold))
                    .foregroundStyle(isCompleted ? .white : habit.displayColor.opacity(0.6))
            }
        }
        .frame(width: config.checkboxSize, height: config.checkboxSize)
        .animation(.spring(duration: 0.25), value: isCompleted)
        .animation(.spring(duration: 0.25), value: isSkipped)
    }

    // iOS: stroke ring with emoji inside
    @ViewBuilder
    private var iOSCompletionIcon: some View {
        ZStack {
            Circle()
                .stroke(
                    isSkipped ? Color.orange : (isCompleted ? habit.displayColor : Color.secondary.opacity(0.25)),
                    lineWidth: 2
                )
                .frame(width: config.checkboxSize, height: config.checkboxSize)
            if isSkipped {
                Image(systemName: "pause.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.orange)
            } else if let emoji = habit.emoji, !emoji.isEmpty {
                Text(emoji)
                    .font(.system(size: config.checkboxSize * 0.55))
                    .opacity(isCompleted ? 1.0 : 0.3)
                    .scaleEffect(isCompleted ? 1.0 : 0.85)
                    .animation(.spring(duration: 0.25, bounce: 0.4), value: isCompleted)
            } else {
                if isCompleted {
                    Circle()
                        .fill(habit.displayColor)
                        .frame(width: config.checkboxSize, height: config.checkboxSize)
                    Image(systemName: "checkmark")
                        .font(.system(size: config.spacingL, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: config.checkboxSize, height: config.checkboxSize)
        .animation(.spring(duration: 0.25), value: isCompleted)
        .animation(.spring(duration: 0.25), value: isSkipped)
    }

    private var skipReasonDisplayText: String? {
        guard isSkipped else { return timeLabel }
        return skipReason.flatMap { $0.isEmpty ? nil : "Skipped · \($0)" } ?? "Skipped"
    }

    private var habitInfo: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(habit.name)
                .font(.system(size: config.spacingM + 6, weight: .semibold))
                .foregroundStyle(isCompleted || isSkipped ? .secondary : .primary)
                .strikethrough(isCompleted)
            if isSkipped {
                let skipText = skipReasonDisplayText ?? "Skipped"
                Group {
                    if skipReason != nil, !(skipReason?.isEmpty ?? true) {
                        Button {
                            onTapSkipReason?(skipText)
                        } label: {
                            Text(skipText)
                                .font(.footnote)
                                .foregroundStyle(.orange)
                                .lineLimit(2)
                                .truncationMode(.tail)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Double tap to show full reason")
                    } else {
                        Text(skipText)
                            .font(.footnote)
                            .foregroundStyle(.orange)
                            .lineLimit(2)
                            .truncationMode(.tail)
                    }
                }
            } else if let sub = skipReasonDisplayText {
                HStack(spacing: 4) {
                    Text(sub)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if isCompleted, let streak = habit.streakIfStarted, streak.currentStreak > 0 {
                        Text("·")
                            .font(.footnote)
                            .foregroundStyle(.tertiary)
                        TallyMarks(count: streak.currentStreak, lineHeight: 13)
                    }
                }
            } else if isCompleted, let streak = habit.streakIfStarted, streak.currentStreak > 0 {
                TallyMarks(count: streak.currentStreak, lineHeight: 13)
            }
            if let window = windowLabel {
                Text(window)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Ad Card (sleek slot for home page ads)

struct AdCardView: View {
    @Environment(\.colorScheme) private var colorScheme
    private let config = LayoutConfig.current

    var body: some View {
        VStack(alignment: .leading, spacing: config.cardRowPaddingVertical) {
            HStack {
                Text("Advertisement".uppercased().map { String($0) }.joined(separator: " "))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("Remove ads") {
                    Task { await PurchaseManager.shared.purchaseRemoveAds() }
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.borderless)
                .tint(Color.brandPurple)
            }
            #if os(iOS)
            AdMobBannerView()
            #endif
        }
        .padding(config.spacingL)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondarySystemGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: config.cardCornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: config.cardCornerRadius)
                .stroke(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05), lineWidth: 1)
        )
    }
}

// MARK: - Scheduled Row (habit + time, for Scheduled card)

struct ScheduledRow: View {
    let habit: Habit
    var onEdit: () -> Void
    var onDelete: () -> Void
    var onViewDescription: (() -> Void)? = nil
    private let config = LayoutConfig.current

    private var timeLabel: String {
        if habit.reminderIntervalMinutes > 0 { return intervalLabel }
        return habit.reminderTimes.isEmpty ? "—" : habit.reminderTimes.first!.formatted(date: .omitted, time: .shortened)
    }

    private var intervalLabel: String {
        let mins = habit.reminderIntervalMinutes
        if mins < 60 { return "Every \(mins) min" }
        if mins % 60 == 0 {
            let h = mins / 60
            return h == 1 ? "Every 1 hr" : "Every \(h) hrs"
        }
        return "Every \(mins / 60) hr \(mins % 60) min"
    }

    private var windowLabel: String? {
        guard habit.reminderIntervalMinutes > 0, let start = habit.reminderTimes.first else { return nil }
        let s = start.formatted(date: .omitted, time: .shortened)
        if let end = habit.reminderEndTime {
            return "\(s) → \(end.formatted(date: .omitted, time: .shortened))"
        }
        return "from \(s)"
    }

    var body: some View {
        HStack(spacing: config.spacingM + 6) {
            Button {
                onViewDescription?()
            } label: {
                HStack(spacing: config.spacingM + 6) {
                    Group {
                        if let emoji = habit.emoji, !emoji.isEmpty {
                            Text(emoji).font(.system(size: config.iconSizeRow + 2))
                        } else {
                            Image(systemName: habit.iconName ?? "circle.fill")
                                .font(.system(size: config.iconSizeRow + 2))
                                .foregroundStyle(habit.displayColor)
                        }
                    }
                    .frame(width: config.iconSizeRow)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(habit.name)
                            .font(.system(size: config.spacingM + 6, weight: .semibold))
                        Text(timeLabel)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        if let window = windowLabel {
                            Text(window)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Menu {
                HabitRowActions(
                    onViewDetails: { onViewDescription?() },
                    onEdit: onEdit,
                    onDelete: onDelete
                )
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: config.iconSizeRow + 2))
                    .foregroundStyle(.secondary)
            }
            .menuIndicator(.hidden)
            .tint(Color.brandPurple)
        }
        .padding(.horizontal, config.spacingL)
        .padding(.vertical, config.spacingM)
        .background(habit.displayColor.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: config.cardCornerRadius))
        .contentShape(Rectangle())
        .contextMenu {
            HabitRowActions(
                onViewDetails: { onViewDescription?() },
                onEdit: onEdit,
                onDelete: onDelete
            )
        }
    }
}

