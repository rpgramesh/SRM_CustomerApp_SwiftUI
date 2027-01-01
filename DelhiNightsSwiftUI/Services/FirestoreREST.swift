import Foundation

/// Firestore REST reader for the SAME project/collections as Flutter
/// (delhinightsapps, menuItems / storeSettings / special_deals).
/// No SDK dependency, so the project compiles in Xcode immediately.
/// Writes, Auth, Google Sign-In, FCM and Stripe native are the next
/// phase via Swift Package Manager (see README + PARITY.md).
enum FirestoreREST {
    static func fetchMenu() async throws -> [MenuItem] {
        guard FirebaseConfig.isConfigured else { throw URLError(.userAuthenticationRequired) }
        let urlString = "https://firestore.googleapis.com/v1/projects/\(FirebaseConfig.projectId)/databases/(default)/documents/menuItems?pageSize=300&key=\(FirebaseConfig.apiKey)"
        guard let url = URL(string: urlString) else { throw URLError(.badURL) }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try parseMenu(data)
    }

    // Minimal Firestore document field parsing (stringValue/doubleValue/
    // integerValue/booleanValue). Defensive: one bad doc never kills the list,
    // same rule as the Flutter order parser fix.
    static func parseMenu(_ data: Data) throws -> [MenuItem] {
        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let docs = root?["documents"] as? [[String: Any]] ?? []
        var items: [MenuItem] = []
        for doc in docs {
            guard let fields = doc["fields"] as? [String: Any] else { continue }
            let name = string(fields, "name")
            if name.isEmpty { continue }
            let fullName = doc["name"] as? String ?? ""
            let id = fullName.split(separator: "/").last.map(String.init) ?? UUID().uuidString
            let inStock = bool(fields, "inStock", default: true)
            let available = bool(fields, "isAvailable", default: true)
            items.append(MenuItem(
                id: id,
                name: name,
                detail: string(fields, "description"),
                price: number(fields, "price"),
                category: string(fields, "category").isEmpty ? "Menu" : string(fields, "category"),
                imageURL: string(fields, "imageUrl").isEmpty ? nil : string(fields, "imageUrl"),
                isAvailable: inStock && available,
                isPopular: bool(fields, "isPopular", default: false),
                emoji: "🍛"
            ))
        }
        return items
    }

    private static func string(_ fields: [String: Any], _ key: String) -> String {
        (fields[key] as? [String: Any])?["stringValue"] as? String ?? ""
    }
    private static func bool(_ fields: [String: Any], _ key: String, default def: Bool) -> Bool {
        (fields[key] as? [String: Any])?["booleanValue"] as? Bool ?? def
    }
    private static func number(_ fields: [String: Any], _ key: String) -> Double {
        let field = fields[key] as? [String: Any]
        if let d = field?["doubleValue"] as? Double { return d }
        if let s = field?["integerValue"] as? String { return Double(s) ?? 0 }
        if let s = field?["stringValue"] as? String { return Double(s) ?? 0 }
        return 0
    }
}
