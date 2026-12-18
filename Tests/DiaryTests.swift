import XCTest
@testable import KhanaTally

final class DiaryTests: XCTestCase {
    func testBreakfastAndMidnightIndia() async throws {
        var india = Calendar(identifier:.gregorian)
        india.timeZone = try XCTUnwrap(TimeZone(identifier:"Asia/Kolkata"))
        let morning = try XCTUnwrap(india.date(from: DateComponents(year:2026,month:12,day:18,hour:9)))
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "/test.json")
        let diary = Diary(file:file)
        let first = try await diary.log("an apple and two slices of bread",at:morning,calendar:india)
        XCTAssertEqual(first.estimate.kcal,265)
        XCTAssertEqual(first.estimate.meal,"Breakfast")
        let second = try await diary.log("2 rotis and dal",at:morning.addingTimeInterval(4*3600),calendar:india)
        XCTAssertEqual(second.estimate.meal,"Lunch")
        let midnight = morning.addingTimeInterval(15*3600)
        let loaded = Diary(file:file)
        let rows = try await loaded.entries(on:midnight.addingTimeInterval(-1),calendar:india)
        XCTAssertEqual(rows.calories,525)
        let next = try await loaded.entries(on:midnight,calendar:india)
        XCTAssertEqual(next.calories,0)
        try await loaded.delete(first.id)
        let after = try await loaded.entries(on:morning,calendar:india)
        XCTAssertEqual(after.calories,260)
        try await loaded.eraseAll()
        let empty = try await loaded.entries(on:morning,calendar:india)
        XCTAssertTrue(empty.isEmpty)
    }
    func testBundledCatalogAndAmbiguity() throws {
        XCTAssertGreaterThan(try FoodEngine.catalog().count,25)
        XCTAssertThrowsError(try FoodEngine.estimate("apple and two breaks",hour:8))
        XCTAssertEqual(try FoodEngine.estimate("दो रोटी और एक कटोरी दाल",hour:19).kcal,260)
    }
    func testSiriActions() async throws {
        try await Diary.shared.eraseAll()
        let intent = LogMeal()
        intent.food = "two idlis and a cup of chai"
        _ = try await intent.perform()
        _ = try await TodayTotal().perform()
        let rows = try await Diary.shared.entries()
        XCTAssertEqual(rows.calories,225)
        try await Diary.shared.delete(try XCTUnwrap(rows.first?.id))
    }
}
