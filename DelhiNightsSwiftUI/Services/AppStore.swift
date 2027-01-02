import Foundation
import SwiftUI

/// Single source of truth, mirrors the Flutter providers.
/// Pickup only. Delivery stays disabled, same as Flutter since 17 Dec 2026,
/// so pickup totals NEVER add a delivery fee or extra tax:
/// total = subtotal - promo - rewards - gift card. GST is included in prices.
enum CartMode { case pickup, reserve }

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
    /// Pickup cart only. Header cart badge and Cart sheet use this.
    @Published var cart: [CartLine] = []
    /// Reserve pre-order cart, completely separate from Pickup.
    @Published var reserveCart: [CartLine] = []
    /// Which cart Menu dish steppers edit. Reserve Browse Menu sets
    /// .reserve; Pickup/Offers/Reorder/Voice use .pickup.
    @Published var cartMode: CartMode = .pickup
    @Published var orders: [Order] = []
    @Published var favourites: Set<String> = []
    @Published var rewardPoints: Int = 886   // sample account, labelled in UI
    @Published var useRewards = false
    @Published var giftCardBalance: Double = 0
    @Published var customerName: String = ""
    @Published var customerMobile: String = ""
    @Published var appliedPromo: Promo? = nil
    @Published var lastMessage: String? = nil
    @Published var storeSettings = StoreSettings()
    @Published var tables: [RestaurantTable] = []
    @Published var lockedTableIds: Set<String> = []
    @Published var promos: [Promo] = SampleData.promos
    @Published var usingSamplePromos = true
    @Published var deals: [SpecialDeal] = SampleData.deals
    @Published var usingSampleDeals = true
    @Published var notifications: [AppNotification] = []
    @Published var loyaltyHistory: [LoyaltyEntry] = []
    @Published var giftCards: [GiftCardRecord] = []
    @Published var referrals: [ReferralRecord] = []
    @Published var reservations: [ReservationRecord] = []
    @Published var promoUsage: [PromoUsage] = []
    @Published var settingsPrefs: [String: Bool] = [
        "push": UserDefaults.standard.object(forKey: "dn_pref_push") as? Bool ?? true,
        "email": UserDefaults.standard.bool(forKey: "dn_pref_email"),
        "orderUpdates": UserDefaults.standard.object(forKey: "dn_pref_orderUpdates") as? Bool ?? true,
        "promos": UserDefaults.standard.bool(forKey: "dn_pref_promos")
    ]
    var unreadNotifications: Int { notifications.filter { !$0.isRead }.count }
    var memberId: String {
        guard let uid = FirebaseService.shared.currentUser?.uid else { return "DN-GUEST" }
        return FirebaseService.memberId(uid: uid)
    }
    var redemptionCode: Int {
        let hash = memberId.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) & 0x7fffffff }
        return 1000 + hash % 9000
    }
    var activeOrder: Order? {
        orders.first { $0.status != .completed && $0.status != .cancelled }
    }
    /// Used promos: user_promo_usage plus paid orders carrying a promo code.
    var usedPromos: [PromoUsage] {
        var byId: [String: PromoUsage] = [:]
        for usage in promoUsage { byId[usage.id] = usage }
        for order in orders where !order.promoCode.isEmpty
            && ["succeeded", "paid"].contains(order.paymentStatus.lowercased())
            && byId[order.id] == nil {
            byId[order.id] = PromoUsage(id: order.id, code: order.promoCode,
                usedAt: order.createdAt, discountAmount: 0, orderAmount: order.total)
        }
        return byId.values.sorted { ($0.usedAt ?? .distantPast) > ($1.usedAt ?? .distantPast) }
    }
    @Published var selectedTables: Set<Int> = []
    @Published var pickupTime: Date = Date().addingTimeInterval(30 * 60)
    var storeClosedNow: Bool { storeSettings.closedNow }
    /// Tables for the selected branch; sample 1-10 until live tables load.
    var branchTables: [RestaurantTable] {
        let live = tables.filter { $0.branchId == branch.id || $0.branchId.isEmpty }
        if !live.isEmpty { return live }
        let caps = [1:2,2:2,3:2,4:2,5:4,6:4,7:4,8:4,9:6,10:8]
        return caps.keys.sorted().map { RestaurantTable(id: "sample\($0)", number: $0, capacity: caps[$0] ?? 2, branchId: branch.id) }
    }
    func lockId(table: Int, date: Date) -> String {
        let fmt = DateFormatter(); fmt.dateFormat = "yyyy-MM-dd"
        let cal = Calendar.current
        return "\(fmt.string(from: date))_table\(table)_\(String(format: "%02d%02d", cal.component(.hour, from: date), cal.component(.minute, from: date)))"
    }
    func isTableLocked(_ table: Int, date: Date) -> Bool {
        lockedTableIds.contains(lockId(table: table, date: date))
    }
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
            guard let self else { return }
            self.menu = items
            self.usingSampleMenu = false
            // Live cart refresh: reprice from menu, remove sold-out lines.
            var removed: [String] = []
            func refreshed(_ lines: [CartLine]) -> [CartLine] {
                lines.compactMap { line in
                    guard let fresh = items.first(where: { $0.id == line.item.id }) else { return line }
                    if !fresh.isAvailable { removed.append(fresh.name); return nil }
                    return CartLine(item: fresh, quantity: line.quantity)
                }
            }
            self.cart = refreshed(self.cart)
            self.reserveCart = refreshed(self.reserveCart)
            if !removed.isEmpty {
                self.lastMessage = "Removed sold-out from cart: \(removed.joined(separator: ", "))"
                self.saveLocal()
            }
        }
        firebase.onOrders = { [weak self] live in
            self?.orders = live
        }
        firebase.onProfile = { [weak self] name, mobile, points, favourites in
            if !name.isEmpty { self?.customerName = name }
            if !mobile.isEmpty { self?.customerMobile = mobile }
            if let points { self?.rewardPoints = points }
            if !favourites.isEmpty { self?.favourites = Set(favourites) }
        }
        firebase.onStore = { [weak self] st in self?.storeSettings = st }
        firebase.onTables = { [weak self] tables in self?.tables = tables }
        firebase.onLockedTables = { [weak self] ids in self?.lockedTableIds = ids }
        firebase.onPromos = { [weak self] promos in
            self?.promos = promos; self?.usingSamplePromos = false
        }
        firebase.onDeals = { [weak self] deals in
            self?.deals = deals; self?.usingSampleDeals = false
        }
        firebase.onGiftBalance = { [weak self] balance in self?.giftCardBalance = balance }
        firebase.onNotifications = { [weak self] items in self?.notifications = items }
        firebase.onLoyaltyHistory = { [weak self] items in self?.loyaltyHistory = items }
        firebase.onGiftCards = { [weak self] cards in self?.giftCards = cards }
        firebase.onReferrals = { [weak self] items in self?.referrals = items }
        firebase.onReservations = { [weak self] items in self?.reservations = items }
        firebase.onPromoUsage = { [weak self] items in self?.promoUsage = items }
        firebase.onSettings = { [weak self] prefs in
            guard let self else { return }
            for (key, value) in prefs where self.settingsPrefs[key] != nil {
                self.settingsPrefs[key] = value
                UserDefaults.standard.set(value, forKey: "dn_pref_\(key)")
            }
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
    func signInWithFacebook() async {
        do { try await firebase.signInWithFacebook(); lastMessage = "Signed in with Facebook" }
        catch { lastMessage = error.localizedDescription }
    }
    func setSetting(_ key: String, _ value: Bool) {
        settingsPrefs[key] = value
        UserDefaults.standard.set(value, forKey: "dn_pref_\(key)")
        Task { await firebase.saveSettings(settingsPrefs) }
    }
    func markNotificationRead(_ item: AppNotification) {
        if let i = notifications.firstIndex(where: { $0.id == item.id }) {
            notifications[i].isRead = true
        }
        Task { await firebase.markNotificationRead(id: item.id) }
    }
    func ensureReferralCode() {
        Task { await firebase.ensureReferralCode(name: customerName.isEmpty ? signedInName : customerName) }
    }
    func applyReferralCode(_ code: String) async {
        do {
            lastMessage = try await firebase.applyReferralCode(code, friendName: customerName.isEmpty ? signedInName : customerName)
        } catch { lastMessage = error.localizedDescription }
    }
    func sendPasswordReset() async {
        do { try await firebase.sendPasswordReset(); lastMessage = "Password reset email sent" }
        catch { lastMessage = error.localizedDescription }
    }
    func claimGiftCard(code: String) async {
        do { try await firebase.claimGiftCard(code: code); lastMessage = "Gift card claimed" }
        catch { lastMessage = error.localizedDescription }
    }
    func submitReview(rating: Int, comment: String, orderId: String) async {
        do { try await firebase.submitReview(rating: rating, comment: comment, orderId: orderId)
             lastMessage = "Thanks for your \(rating)-star review" }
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
        do {
            try firebase.signOut()
            notifications = []; loyaltyHistory = []; giftCards = []
            referrals = []; reservations = []; promoUsage = []
            giftCardBalance = 0; appliedPromo = nil; useRewards = false
            lastMessage = "Signed out"
        }
        catch { lastMessage = error.localizedDescription }
    }

    var categories: [String] {
        if usingSampleMenu { return SampleData.categories }
        return ["All"] + Array(Set(menu.map(\.category))).sorted()
    }
    var cartCount: Int { cart.reduce(0) { $0 + $1.quantity } }
    var pickupCartCount: Int { cartCount }
    var reserveCartCount: Int { reserveCart.reduce(0) { $0 + $1.quantity } }
    var reserveSubtotal: Double { reserveCart.reduce(0) { $0 + $1.total } }
    /// Reserve payable: pre-order subtotal, GST included, no fee/tax.
    /// Promo/rewards/gift discounts belong to Pickup checkout only.
    var reserveTotal: Double { reserveSubtotal }
    var subtotal: Double { cart.reduce(0) { $0 + $1.total } }
    var promoDiscount: Double {
        guard let promo = appliedPromo, subtotal >= promo.minimum else { return 0 }
        var discount = promo.fixedOff > 0 ? promo.fixedOff : subtotal * promo.percentOff / 100
        if promo.maxDiscount > 0 { discount = min(discount, promo.maxDiscount) }
        return min(subtotal, (discount * 100).rounded() / 100)
    }
    var rewardsDiscount: Double {
        // 200 pts = A$10, never more than what is left to pay.
        (useRewards && rewardPoints >= 200) ? min(10.0, max(0, subtotal - promoDiscount)) : 0
    }
    var giftDiscount: Double {
        min(giftCardBalance, max(0, subtotal - promoDiscount - rewardsDiscount))
    }
    /// Pickup total. No delivery fee, no added tax (GST included).
    var total: Double { max(0, subtotal - promoDiscount - rewardsDiscount - giftDiscount) }
    var memberMoney: Double { Double(rewardPoints / 200) * 10.0 }

    func quantity(of item: MenuItem, mode: CartMode? = nil) -> Int {
        let lines = (mode ?? cartMode) == .reserve ? reserveCart : cart
        return lines.first(where: { $0.item.id == item.id })?.quantity ?? 0
    }

    func add(_ item: MenuItem, mode: CartMode? = nil) {
        setQuantity(item, quantity(of: item, mode: mode) + 1, mode: mode)
    }

    func setQuantity(_ item: MenuItem, _ qty: Int, mode: CartMode? = nil) {
        if qty > 0 && !item.isAvailable {
            lastMessage = "\(item.name) is sold out"
            return
        }
        if (mode ?? cartMode) == .reserve {
            if qty <= 0 {
                reserveCart.removeAll(where: { $0.item.id == item.id })
            } else if let i = reserveCart.firstIndex(where: { $0.item.id == item.id }) {
                reserveCart[i].quantity = qty
            } else {
                reserveCart.append(CartLine(item: item, quantity: qty))
            }
        } else {
            if qty <= 0 {
                cart.removeAll(where: { $0.item.id == item.id })
            } else if let i = cart.firstIndex(where: { $0.item.id == item.id }) {
                cart[i].quantity = qty
            } else {
                cart.append(CartLine(item: item, quantity: qty))
            }
        }
        saveLocal()
    }

    func toggleFavourite(_ item: MenuItem) {
        if favourites.contains(item.id) { favourites.remove(item.id) } else { favourites.insert(item.id) }
        saveLocal()
        if isSignedIn { saveProfile() }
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
    func applyPromoCode(_ code: String) {
        let clean = code.trimmingCharacters(in: .whitespaces).uppercased()
        guard !clean.isEmpty else { return }
        if let promo = promos.first(where: { $0.id == clean }) {
            applyPromo(promo)
        } else {
            lastMessage = "Invalid or inactive promo code"
        }
    }

    /// Pickup order. Signed in + Firebase configured: writes to the
    /// shared Firestore `orders` collection with Flutter field names,
    /// so Admin sees it. Otherwise a labelled local trial order.
    /// Returns nil on a live-write failure (cart is kept).
    func placePickupOrder(pickupTime: Date, paymentMethod: String,
                          stripePaymentIntentId: String? = nil,
                          orderId: String? = nil) async -> Order? {
        guard !cart.isEmpty else { lastMessage = "Your cart is empty"; return nil }
        guard storeSettings.isWithinHours(pickupTime) else {
            lastMessage = "Pickup time is outside opening hours. \(storeSettings.statusText)."
            return nil
        }
        let localId = "DN-" + String(Int(Date().timeIntervalSince1970) % 100000)
        var order = Order(
            id: localId,
            branchId: branch.id,
            items: cart.map { OrderItem(name: $0.item.name, price: $0.item.price, quantity: $0.quantity, imageURL: $0.item.imageURL, emoji: $0.item.emoji) },
            total: total,
            status: .pending,
            pickupTime: pickupTime,
            paymentMethod: paymentMethod,
            createdAt: Date(),
            subtotal: subtotal,
            discountAmount: promoDiscount + rewardsDiscount + giftDiscount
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
                "taxAmount": 0,
                "discountAmount": promoDiscount + rewardsDiscount + giftDiscount,
                "totalAmount": total,
                "total": total,
                "status": "pending",
                "paymentMethod": paymentMethod,
                "paymentStatus": stripePaymentIntentId != nil ? "succeeded"
                    : (paymentMethod == "Pay at Counter" ? "pay_at_counter" : "succeeded"),
                "stripePaymentIntentId": stripePaymentIntentId ?? "",
                "paymentIntentId": stripePaymentIntentId ?? "",
                "orderTime": Date(),
                "createdAt": Date(),
                "pickupTime": pickupTime,
                "source": "ios_swiftui"
            ]
            var orderData = data
            if stripePaymentIntentId != nil { orderData["paidAt"] = Date() }
            do {
                order.id = try await firebase.placeOrder(orderData, id: orderId)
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
    func reserveTable(date: Date, guests: Int, durationHours: Double, payment: String,
                      tables chosen: [RestaurantTable] = [], specialRequests: String = "",
                      stripePaymentIntentId: String? = nil,
                      reservationId: String? = nil) async -> Bool {
        let end = date.addingTimeInterval(durationHours * 3600)
        guard date > Date() else { lastMessage = "Please choose a future date and time."; return false }
        guard storeSettings.isWithinHours(date, end: end) else {
            lastMessage = "Table can be booked only during opening hours, and must finish before closing. \(storeSettings.statusText)."
            return false
        }
        let capacity = chosen.reduce(0) { $0 + $1.capacity }
        if !chosen.isEmpty && capacity < guests {
            lastMessage = "Selected tables seat \(capacity), less than \(guests) guests. Add another table."
            return false
        }
        if payment == "Pay Now" && reserveCart.isEmpty {
            lastMessage = "Add pre-order items first, or choose Pay at Counter."
            return false
        }
        if firebaseConfigured && isSignedIn {
            let uid = FirebaseService.shared.currentUser?.uid ?? ""
            let fmt = DateFormatter(); fmt.dateFormat = "yyyy-MM-dd"
            let timeFmt = DateFormatter(); timeFmt.dateFormat = "HH:mm"
            // Lock tables first (same lock ids as Flutter).
            if !chosen.isEmpty {
                do {
                    try await firebase.createTableLocks(
                        lockIds: chosen.map { lockId(table: $0.number, date: date) },
                        tables: chosen.map(\.number),
                        dateText: fmt.string(from: date),
                        timeText: timeFmt.string(from: date))
                } catch {
                    lastMessage = error.localizedDescription
                    return false
                }
            }
            let data: [String: Any] = [
                "userId": uid,
                "customerName": customerName.isEmpty ? signedInName : customerName,
                "customerEmail": signedInEmail ?? "",
                "customerPhone": customerMobile,
                "branchId": branch.id,
                "tableNumber": chosen.first?.number ?? selectedTable ?? 0,
                "tableNumbers": chosen.isEmpty ? (selectedTable.map { [$0] } ?? []) : chosen.map(\.number),
                "capacities": chosen.map(\.capacity),
                "totalCapacity": capacity,
                "tableLockIds": chosen.map { lockId(table: $0.number, date: date) },
                "specialRequests": specialRequests,
                "promoCode": "",
                "promoDiscount": 0,
                "memberMoneyDiscount": 0,
                "giftCardDiscount": 0,
                "date": fmt.string(from: date),
                "time": timeFmt.string(from: date),
                "reservationAt": date,
                "partySize": guests,
                "durationMinutes": Int(durationHours * 60),
                "paymentMethod": payment,
                "paymentStatus": stripePaymentIntentId != nil ? "succeeded"
                    : (payment == "Pay at Counter" ? "pay_at_counter" : "succeeded"),
                "stripePaymentIntentId": stripePaymentIntentId ?? "",
                "paymentIntentId": stripePaymentIntentId ?? "",
                "status": "pending",
                "items": reserveCart.map { line -> [String: Any] in
                    ["name": line.item.name, "price": line.item.price, "quantity": line.quantity]
                },
                "itemsTotal": reserveSubtotal,
                "payableTotal": reserveTotal,
                "source": "ios_swiftui",
                "createdAt": Date(),
                "updatedAt": Date()
            ]
            do {
                _ = try await firebase.placeReservation(data, id: reservationId)
                reserveCart = []; saveLocal()
                return true
            }
            catch { lastMessage = "Reservation not sent: \(error.localizedDescription)"; return false }
        }
        if firebaseConfigured && !isSignedIn {
            lastMessage = "Sign in first so the reservation reaches Admin."
            return false
        }
        reserveCart = []; saveLocal()
        return true // sample mode, labelled in UI
    }

    /// Gift card purchase, after Stripe test payment is verified on
    /// the payment server. Never creates a card before that.
    func buyGiftCard(amount: Double, code: String,
                     stripePaymentIntentId: String) async -> Bool {
        guard isSignedIn, let uid = FirebaseService.shared.currentUser?.uid else {
            lastMessage = "Sign in first to buy a gift card."
            return false
        }
        let expiry = Calendar.current.date(byAdding: .month, value: 12, to: Date()) ?? Date()
        let data: [String: Any] = [
            "code": code,
            "title": "Delhi Nights Gift Card",
            "ownerId": uid,
            "balance": amount,
            "initialBalance": amount,
            "source": "buy",
            "paymentIntentId": stripePaymentIntentId,
            "stripePaymentIntentId": stripePaymentIntentId,
            "paymentStatus": "succeeded",
            "expiresAt": expiry,
            "createdAt": Date(),
            "updatedAt": Date()
        ]
        do {
            try await firebase.createGiftCard(data, id: code)
            lastMessage = "Gift card \(code) bought (Stripe test). Balance \(aud(amount))."
            return true
        } catch {
            lastMessage = "Payment verified but gift card save failed: \(error.localizedDescription) Keep payment reference \(stripePaymentIntentId) and retry saving - do not pay again."
            return false
        }
    }

    func reorder(items: [(OrderItem, Int)]) {
        var added = 0
        for (line, qty) in items where qty > 0 {
            if let item = menu.first(where: { $0.name == line.name }) {
                setQuantity(item, quantity(of: item, mode: .pickup) + qty, mode: .pickup)
                added += qty
            }
        }
        lastMessage = added > 0 ? "Added \(added) items to your pickup cart" : "Those dishes are not on the current menu"
    }

    func reorder(_ order: Order) {
        reorder(items: order.items.map { ($0, $0.quantity) })
    }

    // MARK: - Local persistence
    private struct Saved: Codable {
        var cart: [CartLineCodable]
        var reserveCart: [CartLineCodable]?
        var orders: [Order]
        var favourites: [String]
        var rewardPoints: Int
        var name: String
        var mobile: String
    }
    private struct CartLineCodable: Codable { var item: MenuItem; var quantity: Int }

    private func saveLocal() {
        let saved = Saved(cart: cart.map { CartLineCodable(item: $0.item, quantity: $0.quantity) },
                          reserveCart: reserveCart.map { CartLineCodable(item: $0.item, quantity: $0.quantity) },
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
        reserveCart = (saved.reserveCart ?? []).map { CartLine(item: $0.item, quantity: $0.quantity) }
        orders = saved.orders
        favourites = Set(saved.favourites)
        rewardPoints = saved.rewardPoints
        customerName = saved.name
        customerMobile = saved.mobile
    }

    func saveProfile() {
        saveLocal()
        Task { await firebase.saveProfile(name: customerName, mobile: customerMobile, favourites: Array(favourites)) }
    }
}
