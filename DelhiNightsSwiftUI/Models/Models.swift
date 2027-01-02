import Foundation

struct Branch: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let address: String
    static let all: [Branch] = [
        Branch(id: "cobblebank", name: "Cobblebank", address: "Shop T10/201/243 Ferris Rd, Cobblebank VIC 3338"),
        Branch(id: "truganina", name: "Truganina", address: "24 Infinity Dr, Truganina VIC 3029"),
        Branch(id: "hoppers_crossing", name: "Hoppers Crossing", address: "13 Old Geelong Rd, Hoppers Crossing VIC 3029")
    ]
}

struct MenuItem: Identifiable, Hashable, Codable {
    let id: String
    var name: String
    var detail: String
    var price: Double
    var category: String
    var imageURL: String? = nil
    var isAvailable: Bool = true
    var isPopular: Bool = false
    var isSpecialOffer: Bool = false
    var isVegetarian: Bool = true
    var emoji: String = "🍛"
}

struct CartLine: Identifiable, Hashable {
    var item: MenuItem
    var quantity: Int
    var id: String { item.id }
    var total: Double { item.price * Double(quantity) }
}

struct Promo: Identifiable, Hashable {
    let id: String
    var title: String
    var percentOff: Double
    var minimum: Double
    var note: String
    var fixedOff: Double = 0
    var maxDiscount: Double = 0
    var validUntil: Date? = nil
}

struct LoyaltyEntry: Identifiable, Hashable {
    let id: String
    var points: Int
    var description: String
    var source: String
    var createdAt: Date
}

struct GiftCardRecord: Identifiable, Hashable {
    let id: String
    var code: String
    var title: String
    var balance: Double
    var initialBalance: Double
    var expiresAt: Date?
    var isUsed: Bool { balance <= 0 }
}

struct ReferralRecord: Identifiable, Hashable {
    let id: String
    var friendName: String
    var status: String
    var createdAt: Date?
}

struct ReservationRecord: Identifiable, Hashable {
    let id: String
    var status: String
    var tableNumbers: [Int]
    var partySize: Int
    var dateText: String
    var timeText: String
    var durationMinutes: Int
    var items: [OrderItem]
    var total: Double
    var paymentMethod: String
    var paymentStatus: String
    var createdAt: Date
}

struct AppNotification: Identifiable, Hashable {
    let id: String
    var title: String
    var body: String
    var type: String
    var orderId: String?
    var isRead: Bool
    var createdAt: Date?
}

struct PromoUsage: Identifiable, Hashable {
    let id: String
    var code: String
    var usedAt: Date?
    var discountAmount: Double
    var orderAmount: Double
}

enum OrderStatus: String, Codable, CaseIterable {
    case pending, confirmed, preparing, readyForPickup, completed, cancelled
    var label: String {
        switch self {
        case .pending: return "PENDING"
        case .confirmed: return "CONFIRMED"
        case .preparing: return "PREPARING"
        case .readyForPickup: return "READY"
        case .completed: return "COMPLETED"
        case .cancelled: return "CANCELLED"
        }
    }
    var step: Int {
        switch self {
        case .pending: return 0
        case .confirmed: return 1
        case .preparing: return 2
        case .readyForPickup: return 3
        case .completed: return 4
        case .cancelled: return -1
        }
    }
}

struct Order: Identifiable, Codable {
    var id: String
    var branchId: String
    var items: [OrderItem]
    var total: Double
    var status: OrderStatus
    var pickupTime: Date
    var paymentMethod: String
    var createdAt: Date
    var paymentStatus: String = ""
    var promoCode: String = ""
    var subtotal: Double = 0
    var discountAmount: Double = 0
}

struct OrderItem: Codable, Hashable {
    var name: String
    var price: Double
    var quantity: Int
    var imageURL: String? = nil
    var emoji: String = "🍛"
}

struct SpecialDeal: Identifiable, Hashable {
    let id: String
    var title: String
    var detail: String
    var price: Double
    var kind: String
    var emoji: String
    var imageURL: String? = nil
}

struct RestaurantTable: Identifiable, Hashable {
    let id: String
    var number: Int
    var capacity: Int
    var branchId: String = "cobblebank"
}

/// Live storeSettings/main, same fields as Flutter/Admin.
/// Closed logic matches Flutter storeEffectivelyClosed: holidayClosed
/// always closes; inside today's opening hours the store is open even
/// if Admin "Store open" is OFF (auto-open at opening time); outside
/// opening hours it is closed. No contradictory closed banner at
/// opening time.
struct StoreSettings {
    var loaded = false
    var isOpen = true
    var holidayClosed = false
    var holidayNote = ""
    var busyMode = false
    var prepMinutes = 20
    var busyExtraMinutes = 15
    var hours: [String: String] = [:]
    static let dayNames = ["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday","Sunday"]

    private func minutes(_ text: String) -> Int? {
        let parts = text.trimmingCharacters(in: .whitespaces).split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return nil }
        return h * 60 + m
    }
    /// (openMinute, closeMinute) for a date; close may exceed 1440 overnight.
    func range(for date: Date) -> (Int, Int)? {
        let weekday = Calendar.current.component(.weekday, from: date) // 1 Sun
        let name = Self.dayNames[(weekday + 5) % 7]
        guard let raw = hours[name], !raw.isEmpty,
              !raw.lowercased().contains("closed") else { return nil }
        let parts = raw.split(separator: "-")
        guard parts.count == 2, let open = minutes(String(parts[0])),
              var close = minutes(String(parts[1])) else { return nil }
        if close <= open { close += 1440 }
        return (open, close)
    }
    func isWithinHours(_ date: Date, end: Date? = nil) -> Bool {
        guard loaded else { return true }
        if holidayClosed { return false }
        guard let (open, close) = range(for: date) else { return hours.isEmpty ? isOpen : false }
        let cal = Calendar.current
        let start = cal.startOfDay(for: date).addingTimeInterval(Double(open) * 60)
        let finish = cal.startOfDay(for: date).addingTimeInterval(Double(close) * 60)
        if date < start || date >= finish { return false }
        if let end, end > finish { return false }
        return true
    }
    var closedNow: Bool { loaded && !isWithinHours(Date()) }
    var statusText: String {
        if !loaded { return "Opening hours loading" }
        if holidayClosed { return holidayNote.isEmpty ? "Closed for a holiday" : holidayNote }
        if let (open, close) = range(for: Date()) {
            func fmt(_ mins: Int) -> String {
                let d = Calendar.current.startOfDay(for: Date()).addingTimeInterval(Double(mins % 1440) * 60)
                return d.formatted(date: .omitted, time: .shortened)
            }
            return closedNow ? "Closed now · opens \(fmt(open))" : "Open now · closes \(fmt(close))"
        }
        return isOpen ? "Open now" : "Closed now"
    }
    /// Future 15-minute pickup slots inside opening hours, today+tomorrow.
    func pickupSlots(from: Date = Date(), count: Int = 12) -> [Date] {
        var slots: [Date] = []
        var t = from.addingTimeInterval(Double(prepMinutes + (busyMode ? busyExtraMinutes : 0)) * 60)
        let step = 15.0 * 60
        t = Date(timeIntervalSince1970: ceil(t.timeIntervalSince1970 / step) * step)
        var guardCount = 0
        while slots.count < count && guardCount < 400 {
            if isWithinHours(t) { slots.append(t) }
            t = t.addingTimeInterval(step); guardCount += 1
        }
        return slots
    }
}

/// Sample data mirrors the Flutter screenshots (names/prices/categories)
/// and is labelled in the UI. Replaced by Firestore menuItems once the
/// Firebase iOS config is added. Real dish photos are the restaurant's
/// own delhinights.au images; items without one show the DN logo,
/// exactly like Palak Paneer in Flutter.
enum SampleData {
    static let categories = ["All", "Sweets", "Tiffin Curries", "Tiffin Packs", "Jumbo Packs", "Bulk Packs", "Snacks"]
    static let menu: [MenuItem] = [
        MenuItem(id: "aloo-puri", name: "Aloo Puri", detail: "Two fried breads served with mashed potato curry", price: 12.99, category: "Snacks", isPopular: true, isSpecialOffer: true, emoji: "🫓"),
        MenuItem(id: "butter-chicken", name: "Butter Chicken", detail: "Tender chicken pieces in a rich, creamy tomato sauce", price: 18.99, category: "Tiffin Curries", isPopular: true, isSpecialOffer: true, isVegetarian: false, emoji: "🍗"),
        MenuItem(id: "palak-paneer", name: "Palak Paneer", detail: "Fresh cottage cheese cubes in a creamy spinach sauce", price: 17.99, category: "Tiffin Curries", isSpecialOffer: true, emoji: "🥬"),
        MenuItem(id: "new-edition-sweets", name: "New Edition Mix Sweets", detail: "Khoya peda, roasted khoya peda, dry fruit barfi, motichoor laddu", price: 32.00, category: "Sweets", imageURL: "https://delhinights.au/wp-content/uploads/2026/08/img_3396-scaled.jpeg", isPopular: true, emoji: "🍬"),
        MenuItem(id: "khoya-cashew-sweets", name: "Khoya and Cashew Mix Sweets", detail: "Bikaneri barfi, kaju pista roll, milk peda, milk cake", price: 35.00, category: "Sweets", imageURL: "https://delhinights.au/wp-content/uploads/2026/08/img_3481-scaled.jpeg", isPopular: true, emoji: "🍬"),
        MenuItem(id: "mix-sweets", name: "Mix Sweets (Cashew Nut & Dry Fruit)", detail: "Dry fruit halwa, dryfruit kesar cashew barfi, kaju roll", price: 35.00, category: "Sweets", imageURL: "https://delhinights.au/wp-content/uploads/2026/08/img_2304-1-scaled.jpeg", isPopular: true, emoji: "🍬"),
        MenuItem(id: "dal-tadka", name: "Dal Tadka", detail: "Yellow lentils tempered with ghee and spices", price: 12.99, category: "Tiffin Curries", emoji: "🍲"),
        MenuItem(id: "bhindi", name: "Bhindi", detail: "Okra cooked with onion, tomato and spices", price: 13.99, category: "Tiffin Curries", emoji: "🥘"),
        MenuItem(id: "garlic-naan", name: "Garlic Naan", detail: "Tandoor baked, garlic butter", price: 4.99, category: "Snacks", emoji: "🍞"),
        MenuItem(id: "veg-tiffin-sunday", name: "Veg Tiffin Sunday", detail: "Sunday vegetarian tiffin pack", price: 13.50, category: "Tiffin Packs", imageURL: "https://delhinights.au/wp-content/uploads/2024/10/ChatGPT-Image-May-13-2025-05_11_56-PM.png", emoji: "🍱"),
        MenuItem(id: "nonveg-tiffin-sunday", name: "Non-Veg Tiffin Sunday", detail: "Sunday non-vegetarian tiffin pack", price: 16.50, category: "Tiffin Packs", imageURL: "https://delhinights.au/wp-content/uploads/2024/10/ChatGPT-Image-May-13-2025-05_10_04-PM.png", isVegetarian: false, emoji: "🍱"),
        MenuItem(id: "chilli-paneer-small", name: "Chilli Paneer (Small pack 2.5kg)", detail: "Jumbo veg pack", price: 70.00, category: "Jumbo Packs", emoji: "🌶️"),
        MenuItem(id: "palak-paneer-bulk", name: "Palak Paneer 2kg Pack", detail: "Bulk pack (A$27.50 per kg)", price: 55.00, category: "Bulk Packs", emoji: "🥬"),
        MenuItem(id: "garlic-naan-10", name: "Garlic Naan - 10 Pack", detail: "Bulk pack of 10", price: 30.00, category: "Bulk Packs", emoji: "🍞"),
        MenuItem(id: "samosa", name: "Punjabi Samosa (2)", detail: "Potato pea, tamarind chutney", price: 9.90, category: "Snacks", emoji: "🥟")
    ]
    static let promos: [Promo] = [
        Promo(id: "DEEPAVALI101", title: "DEEPAVALI OFFER", percentOff: 10, minimum: 1, note: "10% off · Minimum order A$1.00 · 1x per customer", validUntil: Date().addingTimeInterval(13 * 24 * 3600)),
        Promo(id: "PONGAL101", title: "PONGAL101", percentOff: 50, minimum: 2, note: "50% off · Minimum order A$2.00 · 1x per customer", validUntil: Date().addingTimeInterval(15 * 24 * 3600))
    ]
    static let deals: [SpecialDeal] = [
        SpecialDeal(id: "sample-party", title: "Party Pack (10-12 people)", detail: "Curries, biryani, naan and dessert tray", price: 299.00, kind: "Party", emoji: "🎉"),
        SpecialDeal(id: "sample-tikka-tray", title: "Chicken Tikka Tray", detail: "Bulk tray for events", price: 95.00, kind: "Bulk", emoji: "🍢"),
        SpecialDeal(id: "sample-biryani-tray", title: "Veg Biryani Tray", detail: "Family takeaway tray", price: 70.00, kind: "Takeaway", emoji: "🍚")
    ]
    /// Sample reorder history matching the Flutter screenshot, labelled
    /// in the UI until sign-in + Firestore orders are wired.
    static func sampleOrders() -> [Order] {
        let day = Calendar.current.date(byAdding: .day, value: -8, to: Date()) ?? Date()
        func item(_ name: String, _ price: Double, _ qty: Int, _ emoji: String) -> OrderItem {
            OrderItem(name: name, price: price, quantity: qty, emoji: emoji)
        }
        let first = [item("Butter Chicken", 18.99, 3, "🍗"), item("Aloo Puri", 12.99, 4, "🫓"),
                     item("Palak Paneer", 17.99, 2, "🥬"), item("Garlic Naan", 4.99, 1, "🍞"),
                     item("Veg Tiffin Sunday", 13.50, 1, "🍱")]
        let second = [item("Chilli Paneer (Small pack 2.5kg)", 70.00, 1, "🌶️"),
                      item("Veg Tiffin Sunday", 13.50, 1, "🍱"), item("Palak Paneer", 17.99, 1, "🥬"),
                      item("Aloo Puri", 12.99, 1, "🫓")]
        return [
            Order(id: "sample-1", branchId: "cobblebank", items: first,
                  total: first.reduce(0) { $0 + $1.price * Double($1.quantity) },
                  status: .pending, pickupTime: day, paymentMethod: "Card (test)", createdAt: day),
            Order(id: "sample-2", branchId: "cobblebank", items: second,
                  total: second.reduce(0) { $0 + $1.price * Double($1.quantity) },
                  status: .pending, pickupTime: day, paymentMethod: "Card (test)", createdAt: day)
        ]
    }
}
