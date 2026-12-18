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
        let before = try await Diary.shared.entries()
        let intent = LogMeal()
        intent.food = "two idlis and a cup of chai"
        _ = try await intent.perform()
        _ = try await TodayTotal().perform()
        let rows = try await Diary.shared.entries()
        XCTAssertEqual(rows.calories,before.calories + 225)
        let added = rows.filter { row in !before.contains(where: { $0.id == row.id }) }
        XCTAssertEqual(added.count,1)
        try await Diary.shared.delete(try XCTUnwrap(added.first?.id))
    }
    func testEncryptedHelper() async throws {
        #if targetEnvironment(simulator)
        guard FileManager.default.fileExists(atPath:Bundle.main.path(forResource:"BridgeTest",ofType:"txt") ?? "") else {
            throw XCTSkip("Only runs against the local CI fixture.")
        }
        let code = "127.0.0.1|" + Data(repeating:7,count:32).base64EncodedString()
        let bridge = try Pairing(code)
        let hello = try await bridge.request("")
        XCTAssertTrue(hello.isEmpty)
        let portions = try await bridge.request("one paneer roll")
        XCTAssertEqual(portions.first?.kcal, 370)
        XCTAssertEqual(portions.first?.name, "1 paneer roll")
        #endif
    }
}
