import Foundation
import SwiftUI

/// Single source of truth, mirrors the Flutter providers:
/// branch (persisted), cart per branch, orders, rewards, favourites.
/// Pickup only. Delivery stays disabled, same as Flutter since 17 Dec 2026.
@MainActor
final class AppStore: ObservableObject {
    @Published var branch: Branch {
        didSet { UserDefaults.standard.set(branch.id, forKey: "selected_branch_id") }
    }
    @Published var menu: [MenuItem] = SampleData.menu
    @Published var usingSampleMenu = true
    @Published var cart: [CartLine] = []
    @Published var orders: [Order] = []
    @Published var favourites: Set<String> = []
    @Published var rewardPoints: Int = 0
    @Published var customerName: String = ""
    @Published var customerMobile: String = ""
    @Published var promoCode: String = ""
    @Published var promoDiscount: Double = 0
    @Published var lastMessage: String? = nil

    init() {
        let saved = UserDefaults.standard.string(forKey: "selected_branch_id")
        branch = Branch.all.first(where: { $0.id == saved }) ?? Branch.all[0]
        loadLocal()
    }

    var categories: [String] {
        ["All"] + Array(Set(menu.map(\.category))).sorted()
    }
    var cartCount: Int { cart.reduce(0) { $0 + $1.quantity } }
    var subtotal: Double { cart.reduce(0) { $0 + $1.total } }
    var total: Double { max(0, subtotal - promoDiscount) }   // pickup fee FREE
    var memberMoney: Double { Double(rewardPoints / 200) * 10.0 }  // 200 pts = A$10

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

    /// Promo check is local/sample until promo_codes is wired via Firestore.
    /// Real rule from Flutter: percentage/fixed, minimum spend, expiry, once per customer.
    func applyPromo() {
        let code = promoCode.trimmingCharacters(in: .whitespaces).uppercased()
        if code.isEmpty { promoDiscount = 0; return }
        if code == "WELCOME10" && subtotal >= 30 {
            promoDiscount = (subtotal * 0.10 * 100).rounded() / 100
            lastMessage = "Promo applied: 10% off (sample check)"
        } else {
            promoDiscount = 0
            lastMessage = "Promo not valid or minimum A$30 not met (sample check)"
        }
    }

    /// Creates a pickup order locally. Firestore write to the shared
    /// `orders` collection is the next wiring step (see PARITY.md);
    /// Admin only shows paid orders, so card orders must be confirmed
    /// by the payment server before they appear there.
    func placePickupOrder(pickupTime: Date, paymentMethod: String) -> Order {
        let order = Order(
            id: "DN-" + String(Int(Date().timeIntervalSince1970) % 100000),
            branchId: branch.id,
            items: cart.map { OrderItem(name: $0.item.name, price: $0.item.price, quantity: $0.quantity) },
            total: total,
            status: .pending,
            pickupTime: pickupTime,
            paymentMethod: paymentMethod,
            createdAt: Date()
        )
        orders.insert(order, at: 0)
        rewardPoints += Int(subtotal)   // 1 point per A$1, same as Flutter
        cart = []
        promoCode = ""
        promoDiscount = 0
        saveLocal()
        return order
    }

    func reorder(_ order: Order) {
        for line in order.items {
            if let item = menu.first(where: { $0.name == line.name }) {
                setQuantity(item, quantity(of: item) + line.quantity)
            }
        }
        lastMessage = "Added to Pickup cart"
    }

    // MARK: - Local persistence (cart/orders survive relaunch)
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
            UserDefaults.standard.set(data, forKey: "dn_swiftui_state")
        }
    }

    private func loadLocal() {
        guard let data = UserDefaults.standard.data(forKey: "dn_swiftui_state"),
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
