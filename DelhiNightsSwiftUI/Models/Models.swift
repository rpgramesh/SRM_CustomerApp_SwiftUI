import Foundation

struct Branch: Identifiable, Hashable, Codable {
    let id: String          // cobblebank / truganina / hoppers_crossing (same ids as Flutter)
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
    var imageURL: String?
    var isAvailable: Bool = true
    var isPopular: Bool = false
    var emoji: String = "🍛"
}

struct CartLine: Identifiable, Hashable {
    var item: MenuItem
    var quantity: Int
    var id: String { item.id }
    var total: Double { item.price * Double(quantity) }
}

enum OrderStatus: String, Codable, CaseIterable {
    case pending, confirmed, preparing, readyForPickup, completed, cancelled
    var label: String {
        switch self {
        case .pending: return "Placed"
        case .confirmed: return "Confirmed"
        case .preparing: return "Preparing"
        case .readyForPickup: return "Ready for pickup"
        case .completed: return "Completed"
        case .cancelled: return "Cancelled"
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
    var paymentMethod: String   // "Pay at Counter" or "Card (test)"
    var createdAt: Date
}

struct OrderItem: Codable, Hashable {
    var name: String
    var price: Double
    var quantity: Int
}

struct SpecialDeal: Identifiable, Hashable {
    let id: String
    var title: String
    var detail: String
    var price: Double
    var kind: String            // Party / Bulk / Takeaway
    var emoji: String
}

/// Sample data is labelled in the UI and replaced by Firestore menuItems
/// once FirebaseConfig is filled in. Prices need owner verification.
enum SampleData {
    static let menu: [MenuItem] = [
        MenuItem(id: "sample-butter-chicken", name: "Butter Chicken", detail: "Creamy tomato makhani, tandoor chicken", price: 25.90, category: "Mains", isPopular: true, emoji: "🍗"),
        MenuItem(id: "sample-lamb-rogan", name: "Lamb Rogan Josh", detail: "Slow-cooked lamb, Kashmiri chilli", price: 26.90, category: "Mains", isPopular: true, emoji: "🥘"),
        MenuItem(id: "sample-daal", name: "Daal Makhani", detail: "Black lentils, butter, cream", price: 25.90, category: "Mains", emoji: "🍲"),
        MenuItem(id: "sample-biryani", name: "Veg Biryani", detail: "Fragrant basmati, saffron, raita", price: 18.90, category: "Biryani", isPopular: true, emoji: "🍚"),
        MenuItem(id: "sample-samosa", name: "Punjabi Samosa (2)", detail: "Potato pea, tamarind chutney", price: 9.90, category: "Snacks", emoji: "🥟"),
        MenuItem(id: "sample-aloo-puri", name: "Aloo Puri", detail: "Spiced potato with puffed puri", price: 14.90, category: "Snacks", emoji: "🫓"),
        MenuItem(id: "sample-naan", name: "Garlic Naan", detail: "Tandoor baked, garlic butter", price: 5.90, category: "Breads", emoji: "🍞"),
        MenuItem(id: "sample-lassi", name: "Mango Lassi", detail: "Alphonso mango, yoghurt", price: 7.90, category: "Drinks", emoji: "🥭")
    ]
    static let deals: [SpecialDeal] = [
        SpecialDeal(id: "sample-party", title: "Party Pack (10-12 people)", detail: "Curries, biryani, naan and dessert tray", price: 299.00, kind: "Party", emoji: "🎉"),
        SpecialDeal(id: "sample-tikka-tray", title: "Chicken Tikka Tray", detail: "Bulk tray for events", price: 95.00, kind: "Bulk", emoji: "🍢"),
        SpecialDeal(id: "sample-biryani-tray", title: "Veg Biryani Tray", detail: "Family takeaway tray", price: 70.00, kind: "Takeaway", emoji: "🍚")
    ]
}
