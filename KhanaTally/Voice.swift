import AppIntents
import Foundation

struct LogMeal: AppIntent {
    static var title: LocalizedStringResource = "Log food"
    static var description = IntentDescription("Say your foods and amounts to estimate calories and save the meal for this time of day.")
    static var openAppWhenRun = false

    @Parameter(title: "Food", requestValueDialog: "What did you eat? For example, an apple and two slices of bread.")
    var food: String

    func perform() async throws -> some IntentResult & ProvidesDialog {
        do {
            let entry = try await Diary.shared.log(food)
            let e = entry.estimate
            return .result(dialog: "Logged \(e.label) for \(e.meal.lowercased()). About \(e.kcal) calories.")
        } catch DiaryError.unclear(let reason) {
            throw $food.needsValueError("Nothing saved. \(reason)")
        }
    }
}

struct TodayTotal: AppIntent {
    static var title: LocalizedStringResource = "Today's calorie total"
    static var description = IntentDescription("Read the estimated calories logged since local midnight.")
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let rows = try await Diary.shared.entries()
        if rows.isEmpty {
            return .result(dialog: "No meals logged today. Your total is zero calories.")
        }
        return .result(dialog: "You've logged about \(rows.calories) calories today.")
    }
}

struct MealShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LogMeal(), phrases: [
            "Log food in \(.applicationName)",
            "Add food in \(.applicationName)",
            "Log a meal in \(.applicationName)",
            "Add a meal to \(.applicationName)"
        ], shortTitle: "Log food", systemImageName: "fork.knife")
        AppShortcut(intent: TodayTotal(), phrases: [
            "What's my calorie total today in \(.applicationName)",
            "What is my calorie total for today in \(.applicationName)",
            "How many calories today in \(.applicationName)",
            "Today's calories in \(.applicationName)"
        ], shortTitle: "Today's calories", systemImageName: "sum")
    }
}
