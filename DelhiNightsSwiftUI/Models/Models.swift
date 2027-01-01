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
    let id: String
    var branchId: String
    var items: [OrderItem]
    var total: Double
    var status: OrderStatus
    var pickupTime: Date
    var paymentMethod: String
    var createdAt: Date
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
        Promo(id: "DEEPAVALI101", title: "DEEPAVALI OFFER", percentOff: 10, minimum: 1, note: "10% off · Minimum order A$1.00 · 1x per customer"),
        Promo(id: "PONGAL101", title: "PONGAL101", percentOff: 50, minimum: 2, note: "50% off · Minimum order A$2.00 · 1x per customer")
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
