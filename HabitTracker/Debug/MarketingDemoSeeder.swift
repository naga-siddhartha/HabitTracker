#if DEBUG
import Foundation

// MARK: - Marketing Demo Seeder
//
// Activated by the -marketingDemo launch argument. Seeds seven sample habits with
// ~120 days of completions (70–90 % fill rate) so the app looks polished in App
// Store screenshots. Stripped entirely from release builds by the #if DEBUG guard.

@MainActor
enum MarketingDemoSeeder {

    static let isActive: Bool = CommandLine.arguments.contains("-marketingDemo")
    static let shouldReset: Bool = CommandLine.arguments.contains("-marketingDemoReset")

    private static let seededKey = "marketing.demo.seeded.v2"

    /// Call once at launch. No-ops when demo is not active or already seeded.
    /// Pass -marketingDemoReset to wipe existing habits and reseed from scratch.
    static func seedIfNeeded(store: HabitStore) {
        guard isActive else { return }
        // Always suppress onboarding and notifications in demo mode.
        UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")

        // Apply forced appearance if requested (macOS: sets AppStorage key directly).
        let args = CommandLine.arguments
        if args.contains("-demoAppearanceDark") {
            UserDefaults.standard.set("dark", forKey: "appearanceMode")
        } else if args.contains("-demoAppearanceLight") {
            UserDefaults.standard.set("light", forKey: "appearanceMode")
        }

        // -marketingDemoReset: wipe store so we always seed fresh demo data.
        // Bypasses the idempotency guards so the seed always runs on reset.
        if shouldReset {
            UserDefaults.standard.removeObject(forKey: seededKey)
            store.deleteAllHabitsImmediate()
            seed(store: store)
            UserDefaults.standard.set(true, forKey: seededKey)
            return
        }

        guard store.fetchHabits().isEmpty else { return }   // idempotent
        guard !UserDefaults.standard.bool(forKey: seededKey) else { return }
        seed(store: store)
        UserDefaults.standard.set(true, forKey: seededKey)
    }

    // MARK: - Private

    private static func seed(store: HabitStore) {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        func ago(_ n: Int) -> Date { cal.date(byAdding: .day, value: -n, to: today)! }

        // History spans ~120 days. Each habit has deterministic "miss" days chosen
        // to look realistic (gaps every 8–15 days) while keeping streaks visible.
        // Day 0 = today. All habits done today except Read a Book (open) and Water
        // (in-progress partial). Current streaks range from 7 to 19 days.

        let totalDays = 120   // days of history seeded (day 1 … day 120)

        // 1. Drink Water — repeating 7× / day (8 AM–10 PM, every 140 min)
        //    Full days: 110/120 = 91 %. Today partial (3/7 = in progress).
        //    Miss on: [12, 23, 35, 47, 61, 73, 85, 97, 109, 118]
        //    Days 1–11 done → streak 11 (yesterday and 10 prior days).
        let water = Habit(name: "Drink Water", emoji: "💧", color: .teal,
                          reminderIntervalMinutes: 140)
        water.createdAt = ago(125)
        store.addHabit(water)
        let waterMisses: Set<Int> = [12, 23, 35, 47, 61, 73, 85, 97, 109, 118]
        for d in 1...totalDays where !waterMisses.contains(d) { addFull(water, ago(d)) }
        addPartial(water, today, count: 3)              // in progress today

        // 2. Exercise — streak 9, done today.
        //    Full days: 109/120 = 91 %.
        //    Miss on: [9, 18, 28, 39, 51, 63, 74, 86, 98, 110, 119]
        let exercise = Habit(name: "Exercise", emoji: "🏃", color: .orange)
        exercise.createdAt = ago(125)
        store.addHabit(exercise)
        let exerciseMisses: Set<Int> = [9, 18, 28, 39, 51, 63, 74, 86, 98, 110, 119]
        for d in 0...totalDays where !exerciseMisses.contains(d) { addFull(exercise, ago(d)) }

        // 3. Journal — streak 19, done today (longest streak for visual impact).
        //    Full days: 112/120 = 93 %.
        //    Miss on: [19, 32, 46, 59, 71, 84, 97, 110]
        let journal = Habit(name: "Journal", emoji: "📓", color: .green)
        journal.createdAt = ago(125)
        store.addHabit(journal)
        let journalMisses: Set<Int> = [19, 32, 46, 59, 71, 84, 97, 110]
        for d in 0...totalDays where !journalMisses.contains(d) { addFull(journal, ago(d)) }

        // 4. Plan Tomorrow — streak 7, done today.
        //    Full days: 109/120 = 91 %.
        //    Miss on: [7, 15, 25, 36, 48, 59, 71, 83, 94, 106, 117]
        let plan = Habit(name: "Plan Tomorrow", emoji: "📋", color: .blue)
        plan.createdAt = ago(125)
        store.addHabit(plan)
        let planMisses: Set<Int> = [7, 15, 25, 36, 48, 59, 71, 83, 94, 106, 117]
        for d in 0...totalDays where !planMisses.contains(d) { addFull(plan, ago(d)) }

        // 5. Practice Instrument — streak 14, done today.
        //    Full days: 112/120 = 93 %.
        //    Miss on: [14, 27, 40, 54, 68, 82, 96, 109]
        let instrument = Habit(name: "Practice Instrument", emoji: "🎸", color: .orange)
        instrument.createdAt = ago(125)
        store.addHabit(instrument)
        let instrumentMisses: Set<Int> = [14, 27, 40, 54, 68, 82, 96, 109]
        for d in 0...totalDays where !instrumentMisses.contains(d) { addFull(instrument, ago(d)) }

        // 6. Meditate — streak 11, done today.
        //    Full days: 111/120 = 92 %.
        //    Miss on: [11, 22, 34, 47, 61, 75, 89, 103, 116]
        let meditate = Habit(name: "Meditate", emoji: "🧘", color: .teal)
        meditate.createdAt = ago(125)
        store.addHabit(meditate)
        let meditateMisses: Set<Int> = [11, 22, 34, 47, 61, 75, 89, 103, 116]
        for d in 0...totalDays where !meditateMisses.contains(d) { addFull(meditate, ago(d)) }

        // 7. Read a Book — NOT done today (open / remaining for visual contrast).
        //    Full days: 110/120 = 92 % (of past days). Streak = 0 since not done today.
        //    Miss on past days: [10, 21, 33, 46, 59, 72, 85, 98, 112] (day 0 simply omitted)
        let reading = Habit(name: "Read a Book", emoji: "📚", color: .red)
        reading.createdAt = ago(125)
        store.addHabit(reading)
        let readingMisses: Set<Int> = [10, 21, 33, 46, 59, 72, 85, 98, 112]
        for d in 1...totalDays where !readingMisses.contains(d) { addFull(reading, ago(d)) }
        // day 0 (today) intentionally omitted — habit is not yet done

        store.save()
    }

    private static func addFull(_ habit: Habit, _ date: Date) {
        let entry = HabitEntry(date: date, isCompleted: true)
        if habit.reminderIntervalMinutes > 0 {
            let startMins = 8 * 60   // 8 AM default
            let endMins   = 22 * 60  // 10 PM default
            let count = max(1, (endMins - startMins) / habit.reminderIntervalMinutes + 1)
            entry.completionCount = count
        }
        habit.entries = (habit.entries ?? []) + [entry]
    }

    private static func addPartial(_ habit: Habit, _ date: Date, count: Int) {
        let entry = HabitEntry(date: date, isCompleted: false)
        entry.completionCount = count
        habit.entries = (habit.entries ?? []) + [entry]
    }
}
#endif
