import Foundation
import CryptoKit
import Security

struct Pairing: Codable {
    let host: String
    let secret: Data
    static let service = "in.khanatally.bridge"
    enum Problem: LocalizedError {
        case code, unavailable, invalid, storage
        var errorDescription: String? {
            switch self {
            case .code: return "Paste the pairing code shown on your computer."
            case .unavailable: return "GPT unavailable. Start the PC helper on the same Wi-Fi or use a listed portion."
            case .invalid: return "That estimate wasn't clear. Please repeat the food and amounts."
            case .storage: return "Could not open the iPhone keychain."
            }
        }
    }
    init(_ code: String) throws {
        let parts = code.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "|")
        guard parts.count == 2, let data = Data(base64Encoded: parts[1]), data.count == 32 else { throw Problem.code }
        let octets = parts[0].components(separatedBy: ".").compactMap { UInt8($0) }
        guard octets.count == 4, octets.map({ String($0) }).joined(separator: ".") == parts[0] else { throw Problem.code }
        var allowed = octets[0] == 10 || (octets[0] == 192 && octets[1] == 168) ||
                (octets[0] == 172 && (16...31).contains(octets[1]))
        #if DEBUG && targetEnvironment(simulator)
        allowed = allowed || parts[0] == "127.0.0.1"
        #endif
        guard allowed else { throw Problem.code }
        host = parts[0]
        secret = data
    }
    static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
         kSecAttrAccount as String: "bridge"]
    }
    static func load() -> Pairing? {
        var q = query
        q[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(Pairing.self, from: data)
    }
    static func disconnect() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Problem.storage }
    }
    func save() throws {
        var q = Self.query
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        q[kSecValueData as String] = try JSONEncoder().encode(self)
        try Self.disconnect()
        guard SecItemAdd(q as CFDictionary, nil) == errSecSuccess else { throw Problem.storage }
    }

    struct Answer: Decodable {
        let id: String
        let error: String?
        let items: [Portion]?
    }
    func request(_ words: String) async throws -> [Portion] {
        let id = UUID().uuidString
        let json = try JSONSerialization.data(withJSONObject: ["text":words,"id":id,"time":Date().timeIntervalSince1970])
        let key = SymmetricKey(data: secret)
        guard let url = URL(string:"http://\(host):43127/estimate"),
              let body = try AES.GCM.seal(json, using:key, authenticating:Data("meal".utf8)).combined
        else { throw Problem.code }
        var req = URLRequest(url:url, cachePolicy:.reloadIgnoringLocalCacheData, timeoutInterval:12)
        req.httpMethod = "POST"
        req.httpBody = body
        req.setValue("application/octet-stream", forHTTPHeaderField:"Content-Type")
        let session = URLSession(configuration:.ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (bytes, response) = try await session.data(for:req)
        guard (response as? HTTPURLResponse)?.statusCode == 200, bytes.count < 16000 else { throw Problem.unavailable }
        let decoded = try AES.GCM.open(AES.GCM.SealedBox(combined:bytes), using:key, authenticating:Data("reply".utf8))
        let answer = try JSONDecoder().decode(Answer.self, from:decoded)
        guard answer.id == id else { throw Problem.invalid }
        if answer.error == "unclear" { throw DiaryError.unclear("Say the full meal with amounts.") }
        guard let items = answer.items, answer.error == nil else { throw Problem.unavailable }
        if words.isEmpty { return [] }
        guard (1...12).contains(items.count), items.allSatisfy({
            (1...4000).contains($0.kcal) && (1...70).contains($0.name.count)
        }) else { throw Problem.invalid }
        return items
    }
}
