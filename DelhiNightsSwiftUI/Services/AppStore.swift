import Foundation
import SwiftUI

/// Single source of truth, mirrors the Flutter providers.
/// Pickup only. Delivery stays disabled, same as Flutter since 17 Dec 2026,
/// so pickup totals NEVER add a delivery fee or extra tax:
/// total = subtotal - promo - rewards - gift card. GST is included in prices.
@MainActor
final class AppStore: ObservableObject {
    // Navigation (Flutter bottom bar: Menu / Offers / Home / Voice / Reorder / More)
    @Published var tab: Int = 2            // start on Home like Flutter
    @Published var searchText: String = ""
    @Published var showCart = false
    @Published var showProfile = false
    @Published var showFavourites = false
    @Published var showQR = false

    @Published var branch: Branch {
        didSet { UserDefaults.standard.set(branch.id, forKey: "selected_branch_id") }
    }
    @Published var menu: [MenuItem] = SampleData.menu
    @Published var usingSampleMenu = true
    @Published var cart: [CartLine] = []
    @Published var orders: [Order] = []
    @Published var favourites: Set<String> = []
    @Published var rewardPoints: Int = 886   // sample account, labelled in UI
    @Published var useRewards = false
    @Published var giftCardBalance: Double = 0
    @Published var customerName: String = ""
    @Published var customerMobile: String = ""
    @Published var appliedPromo: Promo? = nil
    @Published var lastMessage: String? = nil

    init() {
        let saved = UserDefaults.standard.string(forKey: "selected_branch_id")
        branch = Branch.all.first(where: { $0.id == saved }) ?? Branch.all[0]
        loadLocal()
        if orders.isEmpty { orders = SampleData.sampleOrders() }
    }

    var categories: [String] {
        if usingSampleMenu { return SampleData.categories }
        return ["All"] + Array(Set(menu.map(\.category))).sorted()
    }
    var cartCount: Int { cart.reduce(0) { $0 + $1.quantity } }
    var subtotal: Double { cart.reduce(0) { $0 + $1.total } }
    var promoDiscount: Double {
        guard let promo = appliedPromo, subtotal >= promo.minimum else { return 0 }
        return (subtotal * promo.percentOff / 100 * 100).rounded() / 100
    }
    var rewardsDiscount: Double {
        (useRewards && rewardPoints >= 200) ? 10.0 : 0   // 200 pts = A$10
    }
    var giftDiscount: Double {
        min(giftCardBalance, max(0, subtotal - promoDiscount - rewardsDiscount))
    }
    /// Pickup total. No delivery fee, no added tax (GST included).
    var total: Double { max(0, subtotal - promoDiscount - rewardsDiscount - giftDiscount) }
    var memberMoney: Double { Double(rewardPoints / 200) * 10.0 }

    func quantity(of item: MenuItem) -> Int {
        cart.first(where: { $0.item.id == item.id })?.quantity ?? 0
    }

    func add(_ item: MenuItem) {
        guard item.isAvailable else { lastMessage = "\(item.name) is sold out"; return }
        if let i = cart.firstIndex(where: { $0.item.id == item.id }) {
            cart[i].quantity += 1
        } else {
            cart.append(CartLine(item: item, quantity: 1))
        }
        saveLocal()
    }

    func setQuantity(_ item: MenuItem, _ qty: Int) {
        if qty <= 0 {
            cart.removeAll(where: { $0.item.id == item.id })
        } else if let i = cart.firstIndex(where: { $0.item.id == item.id }) {
            cart[i].quantity = qty
        } else {
            cart.append(CartLine(item: item, quantity: qty))
        }
        saveLocal()
    }

    func toggleFavourite(_ item: MenuItem) {
        if favourites.contains(item.id) { favourites.remove(item.id) } else { favourites.insert(item.id) }
        saveLocal()
    }

    func applyPromo(_ promo: Promo) {
        if subtotal < promo.minimum {
            lastMessage = "\(promo.id) needs a minimum order of \(aud(promo.minimum))"
            return
        }
        appliedPromo = promo
        lastMessage = "\(promo.id) applied"
    }

    func removePromo() { appliedPromo = nil }

    /// Local pickup order. Firestore write to the shared `orders`
    /// collection + Stripe confirmation are the next wiring steps
    /// (see PARITY.md). Rewards: earn 1 pt/A$1, redeem 200 pts = A$10.
    func placePickupOrder(pickupTime: Date, paymentMethod: String) -> Order {
        let order = Order(
            id: "DN-" + String(Int(Date().timeIntervalSince1970) % 100000),
            branchId: branch.id,
            items: cart.map { OrderItem(name: $0.item.name, price: $0.item.price, quantity: $0.quantity, imageURL: $0.item.imageURL, emoji: $0.item.emoji) },
            total: total,
            status: .pending,
            pickupTime: pickupTime,
            paymentMethod: paymentMethod,
            createdAt: Date()
        )
        orders.insert(order, at: 0)
        if rewardsDiscount > 0 { rewardPoints -= 200 }
        rewardPoints += Int(subtotal)
        giftCardBalance -= giftDiscount
        cart = []
        appliedPromo = nil
        useRewards = false
        saveLocal()
        return order
    }

    func reorder(items: [(OrderItem, Int)]) {
        var added = 0
        for (line, qty) in items where qty > 0 {
            if let item = menu.first(where: { $0.name == line.name }) {
                setQuantity(item, quantity(of: item) + qty)
                added += qty
            }
        }
        lastMessage = added > 0 ? "Added \(added) items to your cart" : "Those dishes are not on the current menu"
    }

    func reorder(_ order: Order) {
        reorder(items: order.items.map { ($0, $0.quantity) })
    }

    // MARK: - Local persistence
    private struct Saved: Codable {
        var cart: [CartLineCodable]
        var orders: [Order]
        var favourites: [String]
        var rewardPoints: Int
        var name: String
        var mobile: String
    }
    private struct CartLineCodable: Codable { var item: MenuItem; var quantity: Int }

    private func saveLocal() {
        let saved = Saved(cart: cart.map { CartLineCodable(item: $0.item, quantity: $0.quantity) },
                          orders: orders, favourites: Array(favourites),
                          rewardPoints: rewardPoints, name: customerName, mobile: customerMobile)
        if let data = try? JSONEncoder().encode(saved) {
            UserDefaults.standard.set(data, forKey: "dn_swiftui_state_v2")
        }
    }

    private func loadLocal() {
        guard let data = UserDefaults.standard.data(forKey: "dn_swiftui_state_v2"),
              let saved = try? JSONDecoder().decode(Saved.self, from: data) else { return }
        cart = saved.cart.map { CartLine(item: $0.item, quantity: $0.quantity) }
        orders = saved.orders
        favourites = Set(saved.favourites)
        rewardPoints = saved.rewardPoints
        customerName = saved.name
        customerMobile = saved.mobile
    }

    func saveProfile() { saveLocal() }
}
