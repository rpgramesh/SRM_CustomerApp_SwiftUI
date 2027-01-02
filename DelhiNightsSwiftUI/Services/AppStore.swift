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
    @Published var selectedTable: Int? = UserDefaults.standard.object(forKey: "selected_table") as? Int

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
    // Firebase (delhinightsapps). Live only with the real
    // GoogleService-Info.plist for this bundle id; sample otherwise.
    @Published var firebaseConfigured = false
    @Published var firebaseSetupProblem = ""
    @Published var signedInEmail: String? = nil
    @Published var signedInName: String = ""
    @Published var isGuest: Bool = UserDefaults.standard.bool(forKey: "dn_guest_mode")
    var isSignedIn: Bool { signedInEmail != nil }
    private let firebase = FirebaseService.shared

    init() {
        let saved = UserDefaults.standard.string(forKey: "selected_branch_id")
        branch = Branch.all.first(where: { $0.id == saved }) ?? Branch.all[0]
        loadLocal()
        if orders.isEmpty { orders = SampleData.sampleOrders() }
        startFirebase()
    }

    private func startFirebase() {
        firebase.onUser = { [weak self] user in
            self?.signedInEmail = user?.email
            if user != nil {
                self?.isGuest = false
                UserDefaults.standard.set(false, forKey: "dn_guest_mode")
            }
            self?.signedInName = user?.displayName ?? ""
            if user == nil, self?.firebaseConfigured == true {
                self?.orders = SampleData.sampleOrders()
            }
        }
        firebase.onMenu = { [weak self] items in
            self?.menu = items
            self?.usingSampleMenu = false
        }
        firebase.onOrders = { [weak self] live in
            self?.orders = live
        }
        firebase.onProfile = { [weak self] name, mobile, points in
            if !name.isEmpty { self?.customerName = name }
            if !mobile.isEmpty { self?.customerMobile = mobile }
            if let points { self?.rewardPoints = points }
        }
        firebase.onError = { [weak self] message in self?.lastMessage = message }
        firebase.start()
        firebaseConfigured = firebase.configured
        firebaseSetupProblem = firebase.setupProblem
    }

    func signIn(email: String, password: String) async {
        do { try await firebase.signIn(email: email, password: password); lastMessage = "Signed in" }
        catch { lastMessage = error.localizedDescription }
    }
    func createAccount(email: String, password: String) async {
        do { try await firebase.createAccount(email: email, password: password); lastMessage = "Account created" }
        catch { lastMessage = error.localizedDescription }
    }
    func signInWithGoogle() async {
        do { try await firebase.signInWithGoogle(); lastMessage = "Signed in with Google" }
        catch { lastMessage = error.localizedDescription }
    }
    func continueAsGuest() {
        isGuest = true
        UserDefaults.standard.set(true, forKey: "dn_guest_mode")
        lastMessage = "Continuing as guest. Sign in before checkout."
    }
    func signOut() {
        do { try firebase.signOut(); lastMessage = "Signed out" }
        catch { lastMessage = error.localizedDescription }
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

    /// Table QR scanned/entered: remember table (+ branch if in QR),
    /// go to Home so the customer can order for that table.
    func applyTableQR(table: Int, branchId: String?) {
        selectedTable = table
        UserDefaults.standard.set(table, forKey: "selected_table")
        if let branchId, let match = Branch.all.first(where: { $0.id == branchId }) {
            branch = match
        }
        tab = 2
        lastMessage = "Table \(table) at \(branch.name) selected. Add dishes, then checkout or reserve."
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

    /// Pickup order. Signed in + Firebase configured: writes to the
    /// shared Firestore `orders` collection with Flutter field names,
    /// so Admin sees it. Otherwise a labelled local trial order.
    /// Returns nil on a live-write failure (cart is kept).
    func placePickupOrder(pickupTime: Date, paymentMethod: String) async -> Order? {
        let localId = "DN-" + String(Int(Date().timeIntervalSince1970) % 100000)
        var order = Order(
            id: localId,
            branchId: branch.id,
            items: cart.map { OrderItem(name: $0.item.name, price: $0.item.price, quantity: $0.quantity, imageURL: $0.item.imageURL, emoji: $0.item.emoji) },
            total: total,
            status: .pending,
            pickupTime: pickupTime,
            paymentMethod: paymentMethod,
            createdAt: Date()
        )
        if firebaseConfigured && isSignedIn {
            let uid = FirebaseService.shared.currentUser?.uid ?? ""
            let data: [String: Any] = [
                "customerId": uid,
                "userId": uid,
                "customerName": customerName.isEmpty ? signedInName : customerName,
                "customerEmail": signedInEmail ?? "",
                "customerPhone": customerMobile,
                "customerAddress": "",
                "branchId": branch.id,
                "tableNumber": selectedTable ?? 0,
                "tableNumbers": selectedTable.map { [$0] } ?? [],
                "orderType": "pickup",
                "items": cart.map { line -> [String: Any] in
                    ["name": line.item.name, "price": line.item.price,
                     "quantity": line.quantity, "imageUrl": line.item.imageURL ?? ""]
                },
                "subtotal": subtotal,
                "promoCode": appliedPromo?.id ?? "",
                "promoDiscount": promoDiscount,
                "memberMoneyDiscount": rewardsDiscount,
                "giftCardDiscount": giftDiscount,
                "deliveryFee": 0,
                "totalAmount": total,
                "total": total,
                "status": "pending",
                "paymentMethod": paymentMethod,
                "paymentStatus": paymentMethod == "Pay at Counter" ? "pay_at_counter" : "test_pending_stripe",
                "orderTime": Date(),
                "pickupTime": pickupTime,
                "source": "ios_swiftui"
            ]
            do {
                order.id = try await firebase.placeOrder(data)
            } catch {
                lastMessage = "Order not sent to Admin: \(error.localizedDescription)"
                return nil
            }
        } else if firebaseConfigured && !isSignedIn {
            lastMessage = "Sign in first so the order reaches Admin. Cart kept."
            return nil
        }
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

    /// Table reservation. Signed in + configured: writes `reservations`
    /// with Flutter field names. Table choice/locks still pending.
    func reserveTable(date: Date, guests: Int, durationHours: Double, payment: String) async -> Bool {
        if firebaseConfigured && isSignedIn {
            let uid = FirebaseService.shared.currentUser?.uid ?? ""
            let fmt = DateFormatter(); fmt.dateFormat = "yyyy-MM-dd"
            let timeFmt = DateFormatter(); timeFmt.dateFormat = "HH:mm"
            let data: [String: Any] = [
                "userId": uid,
                "customerName": customerName.isEmpty ? signedInName : customerName,
                "customerEmail": signedInEmail ?? "",
                "customerPhone": customerMobile,
                "branchId": branch.id,
                "tableNumber": selectedTable ?? 0,
                "tableNumbers": selectedTable.map { [$0] } ?? [],
                "date": fmt.string(from: date),
                "time": timeFmt.string(from: date),
                "reservationAt": date,
                "partySize": guests,
                "durationMinutes": Int(durationHours * 60),
                "paymentMethod": payment,
                "paymentStatus": payment == "Pay at Counter" ? "pay_at_counter" : "test_pending_stripe",
                "status": "pending",
                "items": cart.map { line -> [String: Any] in
                    ["name": line.item.name, "price": line.item.price, "quantity": line.quantity]
                },
                "itemsTotal": subtotal,
                "payableTotal": total,
                "source": "ios_swiftui",
                "createdAt": Date(),
                "updatedAt": Date()
            ]
            do { _ = try await firebase.placeReservation(data); return true }
            catch { lastMessage = "Reservation not sent: \(error.localizedDescription)"; return false }
        }
        if firebaseConfigured && !isSignedIn {
            lastMessage = "Sign in first so the reservation reaches Admin."
            return false
        }
        return true // sample mode, labelled in UI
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

    func saveProfile() {
        saveLocal()
        Task { await firebase.saveProfile(name: customerName, mobile: customerMobile) }
    }
}
