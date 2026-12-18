import Foundation
import JavaScriptCore

struct Portion: Codable, Identifiable {
    let name: String
    let unit: String
    let kcal: Int
    let quantity: Double?
    var id: String { name }
}

struct Estimate: Codable {
    let label: String
    let meal: String
    let kcal: Int
    let items: [Portion]
    var source: String?
}

struct Entry: Codable, Identifiable {
    let id: UUID
    let date: Date
    let estimate: Estimate
}

enum DiaryError: LocalizedError {
    case engine, unclear(String)
    var errorDescription: String? {
        switch self {
        case .engine: return "The food list could not be loaded."
        case let .unclear(reason): return reason
        }
    }
}

enum FoodEngine {
    private static func run(_ method: String, _ arguments: [Any]) throws -> Data {
        guard let url = Bundle.main.url(forResource: "Meals", withExtension: "js"),
              let context = JSContext() else { throw DiaryError.engine }
        context.evaluateScript(try String(contentsOf: url, encoding: .utf8))
        guard context.exception == nil,
              let engine = context.objectForKeyedSubscript("Meals"),
              let value = engine.invokeMethod(method, withArguments: arguments),
              context.exception == nil, value.isString, let json = value.toString()
        else { throw DiaryError.engine }
        return Data(json.utf8)
    }

    static func estimate(_ words: String, hour: Int) throws -> Estimate {
        let data = try run("evaluate", [words, hour])
        struct Failure: Decodable { let error: String }
        if let failure = try? JSONDecoder().decode(Failure.self, from: data) {
            throw DiaryError.unclear(failure.error)
        }
        return try JSONDecoder().decode(Estimate.self, from: data)
    }

    static func catalog() throws -> [Portion] {
        try JSONDecoder().decode([Portion].self, from: run("catalog", []))
    }

    static func resolve(_ words: String, hour: Int) async throws -> Estimate {
        guard !words.isEmpty, words.count <= 350 else { throw DiaryError.unclear("Use a shorter meal description.") }
        let offline = Result { try estimate(words, hour: hour) }
        if words.range(of: #"\bbreaks?\b"#, options: [.regularExpression,.caseInsensitive]) != nil {
            return try offline.get()
        }
        guard let bridge = Pairing.load() else { return try offline.get() }
        do {
            let portions = try await bridge.request(words)
            let category = try run("group", [hour])
            guard let meal = String(data:category, encoding:.utf8) else { throw DiaryError.engine }
            return Estimate(label: portions.map(\.name).joined(separator:", "), meal:meal,
                            kcal:portions.reduce(0) { $0 + $1.kcal }, items:portions, source:"GPT")
        } catch DiaryError.unclear(let reason) {
            throw DiaryError.unclear(reason)
        } catch {
            guard var local = try? offline.get() else { throw Pairing.Problem.unavailable }
            local.source = "Offline fallback"
            return local
        }
    }
}

extension Array where Element == Entry {
    var calories: Int { reduce(0) { $0 + $1.estimate.kcal } }
}

// Both app shortcuts run in the main app process, sharing this serial writer.
actor Diary {
    static let shared = Diary()
    private let file: URL

    init(file: URL = URL.applicationSupportDirectory.appendingPathComponent("KhanaTally/entries.json")) {
        self.file = file
    }

    private func read() throws -> [Entry] {
        guard FileManager.default.fileExists(atPath: file.path) else { return [] }
        return try JSONDecoder().decode([Entry].self, from: Data(contentsOf: file))
    }

    private func write(_ entries: [Entry]) throws {
        var folder = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try folder.setResourceValues(flags)
        try JSONEncoder().encode(entries).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        NotificationCenter.default.post(name: .diaryChanged, object: nil)
    }

    func entries(on date: Date = .now, calendar: Calendar = .current) throws -> [Entry] {
        try read().filter { calendar.isDate($0.date, inSameDayAs: date) }.sorted { $0.date > $1.date }
    }

    @discardableResult
    func log(_ words: String, at date: Date = .now, calendar: Calendar = .current) async throws -> Entry {
        let estimate = try await FoodEngine.resolve(words, hour: calendar.component(.hour, from: date))
        try Task.checkCancellation()
        let entry = Entry(id: UUID(), date: date, estimate: estimate)
        var entries = try read()
        entries.append(entry)
        try write(entries)
        return entry
    }

    func delete(_ id: UUID) throws {
        try write(read().filter { $0.id != id })
    }

    func eraseAll() throws { try write([]) }
}

extension Notification.Name {
    static let diaryChanged = Notification.Name("KhanaTally.DiaryChanged")
}
