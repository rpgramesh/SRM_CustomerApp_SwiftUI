
import Foundation
import UIKit
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import GoogleSignIn
import AuthenticationServices

/// Firebase integration for the SAME project as Flutter: delhinightsapps.
/// Live only when a real GoogleService-Info.plist for this bundle id
/// (com.delhinights.restaurantapp) is in the app bundle.
/// The committed plist is a placeholder template, so the app safely
/// stays in labelled sample mode until Ramesh adds the real file
/// downloaded from Firebase Console (see README, Firebase setup).
@MainActor
final class FirebaseService {
    static let shared = FirebaseService()
    private(set) var configured = false
    private(set) var setupProblem = "GoogleService-Info.plist is still the placeholder template."
    private var authHandle: AuthStateDidChangeListenerHandle?
    private var menuListener: ListenerRegistration?
    private var ordersListener: ListenerRegistration?
    private var storeListener: ListenerRegistration?
    private var tablesListener: ListenerRegistration?
    private var promosListener: ListenerRegistration?
    private var dealsListener: ListenerRegistration?
    private var giftListener: ListenerRegistration?
    private var locksListener: ListenerRegistration?
    private var notificationsListener: ListenerRegistration?
    var onUser: ((User?) -> Void)?
    var onMenu: (([MenuItem]) -> Void)?
    var onOrders: (([Order]) -> Void)?
    var onProfile: ((_ name: String, _ mobile: String, _ points: Int?, _ favourites: [String]) -> Void)?
    var onError: ((String) -> Void)?
    var onStore: ((StoreSettings) -> Void)?
    var onTables: (([RestaurantTable]) -> Void)?
    var onPromos: (([Promo]) -> Void)?
    var onDeals: (([SpecialDeal]) -> Void)?
    var onGiftBalance: ((Double) -> Void)?
    var onLockedTables: ((Set<String>) -> Void)?
    var onNotifications: (([String]) -> Void)?

    private init() {}

    func start() {
        guard !configured else { return }
        guard let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
              let dict = NSDictionary(contentsOfFile: path) as? [String: Any] else {
            setupProblem = "GoogleService-Info.plist missing from the app bundle."
            return
        }
        let project = dict["PROJECT_ID"] as? String ?? ""
        let bundle = dict["BUNDLE_ID"] as? String ?? ""
        let apiKey = dict["API_KEY"] as? String ?? ""
        let appId = dict["GOOGLE_APP_ID"] as? String ?? ""
        guard project == "delhinightsapps",
              bundle == Bundle.main.bundleIdentifier,
              !apiKey.isEmpty, !apiKey.hasPrefix("REPLACE"),
              appId.contains(":ios:") else {
            setupProblem = "Add the real GoogleService-Info.plist for bundle com.delhinights.restaurantapp from Firebase Console delhinightsapps."
            return
        }
        if FirebaseApp.app() == nil { FirebaseApp.configure() }
        configured = FirebaseApp.app() != nil
        guard configured else { setupProblem = "Firebase failed to configure."; return }
        setupProblem = ""
        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                self?.onUser?(user)
                self?.watchOrders(uid: user?.uid)
                self?.watchGiftCards(uid: user?.uid)
                self?.watchNotifications(uid: user?.uid)
                if let user { await self?.loadProfile(uid: user.uid) }
            }
        }
        watchMenu()
        watchStore(); watchTables(); watchPromos(); watchDeals(); watchLocks()
    }

    // MARK: Live store / tables / promos / deals (same collections as Flutter)
    private func watchStore() {
        storeListener?.remove()
        storeListener = Firestore.firestore().collection("storeSettings").document("main")
            .addSnapshotListener { [weak self] snap, _ in
                guard let d = snap?.data() else { return }
                var st = StoreSettings()
                st.loaded = true
                st.isOpen = (d["isOpen"] as? Bool) ?? true
                st.holidayClosed = (d["holidayClosed"] as? Bool) ?? false
                st.holidayNote = d["holidayNote"] as? String ?? ""
                st.busyMode = (d["busyMode"] as? Bool) ?? false
                st.prepMinutes = (d["prepMinutes"] as? NSNumber)?.intValue ?? 20
                st.busyExtraMinutes = (d["busyExtraMinutes"] as? NSNumber)?.intValue ?? 15
                if let h = d["hours"] as? [String: Any] {
                    st.hours = h.compactMapValues { $0 as? String }
                }
                Task { @MainActor in self?.onStore?(st) }
            }
    }
    private func watchTables() {
        tablesListener?.remove()
        tablesListener = Firestore.firestore().collection("restaurantTables")
            .addSnapshotListener { [weak self] snap, _ in
                let tables = (snap?.documents ?? []).compactMap { doc -> RestaurantTable? in
                    let d = doc.data()
                    guard let number = (d["number"] as? NSNumber)?.intValue else { return nil }
                    if (d["isActive"] as? Bool) == false { return nil }
                    return RestaurantTable(id: doc.documentID, number: number,
                        capacity: (d["capacity"] as? NSNumber)?.intValue ?? 2,
                        branchId: d["branchId"] as? String ?? "cobblebank")
                }.sorted { $0.number < $1.number }
                if !tables.isEmpty { Task { @MainActor in self?.onTables?(tables) } }
            }
    }
    private func watchLocks() {
        locksListener?.remove()
        locksListener = Firestore.firestore().collection("tableLocks")
            .addSnapshotListener { [weak self] snap, _ in
                let ids = Set((snap?.documents ?? []).map(\.documentID))
                Task { @MainActor in self?.onLockedTables?(ids) }
            }
    }
    private func watchPromos() {
        promosListener?.remove()
        promosListener = Firestore.firestore().collection("promo_codes")
            .whereField("isActive", isEqualTo: true)
            .addSnapshotListener { [weak self] snap, _ in
                let promos = (snap?.documents ?? []).compactMap { doc -> Promo? in
                    let d = doc.data()
                    let code = (d["code"] as? String ?? "").uppercased()
                    guard !code.isEmpty else { return nil }
                    if let until = (d["validUntil"] as? NSNumber)?.doubleValue,
                       until > 0, Date(timeIntervalSince1970: until / 1000) < Date() { return nil }
                    let type = d["type"] as? String ?? "percentage"
                    let value = (d["value"] as? NSNumber)?.doubleValue ?? 0
                    let minimum = (d["minOrderAmount"] as? NSNumber)?.doubleValue ?? 0
                    let note = type == "percentage"
                        ? "\(Int(value))% off · Minimum order \(aud(minimum))"
                        : "\(aud(value)) off · Minimum order \(aud(minimum))"
                    return Promo(id: code, title: d["title"] as? String ?? code,
                                 percentOff: type == "percentage" ? value : 0,
                                 minimum: minimum, note: note,
                                 fixedOff: type == "percentage" ? 0 : value,
                                 maxDiscount: (d["maxDiscountAmount"] as? NSNumber)?.doubleValue ?? 0)
                }
                if !promos.isEmpty { Task { @MainActor in self?.onPromos?(promos) } }
            }
    }
    private func watchDeals() {
        dealsListener?.remove()
        dealsListener = Firestore.firestore().collection("special_deals")
            .whereField("isPublished", isEqualTo: true)
            .whereField("isActive", isEqualTo: true)
            .addSnapshotListener { [weak self] snap, error in
                // Permission-denied until special_deals rules are published:
                // keep labelled sample deals, do not spam an error alert.
                guard error == nil else { return }
                let deals = (snap?.documents ?? []).map { doc -> SpecialDeal in
                    let d = doc.data()
                    return SpecialDeal(id: doc.documentID,
                        title: d["title"] as? String ?? d["name"] as? String ?? "Special deal",
                        detail: d["description"] as? String ?? d["detail"] as? String ?? "",
                        price: (d["price"] as? NSNumber)?.doubleValue ?? 0,
                        kind: d["kind"] as? String ?? d["category"] as? String ?? "Deal",
                        emoji: "🎁",
                        imageURL: (d["imageUrl"] as? String).flatMap { $0.isEmpty ? nil : $0 })
                }
                if !deals.isEmpty { Task { @MainActor in self?.onDeals?(deals) } }
            }
    }
    private func watchGiftCards(uid: String?) {
        giftListener?.remove(); giftListener = nil
        guard configured, let uid else { return }
        giftListener = Firestore.firestore().collection("gift_cards")
            .whereField("ownerId", isEqualTo: uid)
            .addSnapshotListener { [weak self] snap, _ in
                let total = (snap?.documents ?? []).reduce(0.0) {
                    $0 + max(0, ($1.data()["balance"] as? NSNumber)?.doubleValue ?? 0)
                }
                Task { @MainActor in self?.onGiftBalance?(total) }
            }
    }
    private func watchNotifications(uid: String?) {
        notificationsListener?.remove(); notificationsListener = nil
        guard configured, uid != nil else { return }
        notificationsListener = Firestore.firestore().collection("notifications")
            .whereField("audience", isEqualTo: "customer")
            .addSnapshotListener { [weak self] snap, _ in
                let titles = (snap?.documents ?? []).compactMap { doc -> String? in
                    let d = doc.data()
                    if let owner = d["userId"] as? String, !owner.isEmpty, owner != uid { return nil }
                    let title = d["title"] as? String ?? ""
                    let body = d["body"] as? String ?? d["message"] as? String ?? ""
                    return title.isEmpty ? nil : (body.isEmpty ? title : "\(title) - \(body)")
                }
                Task { @MainActor in self?.onNotifications?(titles) }
            }
    }

    /// Claim a gift card by code (rules: unowned card -> own uid only).
    func claimGiftCard(code: String) async throws {
        guard configured, let user = currentUser else {
            throw NSError(domain: "DN", code: 7, userInfo: [NSLocalizedDescriptionKey: "Sign in first to claim a gift card."])
        }
        let snap = try await Firestore.firestore().collection("gift_cards")
            .whereField("code", isEqualTo: code.uppercased()).getDocuments()
        guard let doc = snap.documents.first else {
            throw NSError(domain: "DN", code: 8, userInfo: [NSLocalizedDescriptionKey: "Gift card code not found."])
        }
        let owner = doc.data()["ownerId"] as? String ?? ""
        guard owner.isEmpty || owner == user.uid else {
            throw NSError(domain: "DN", code: 9, userInfo: [NSLocalizedDescriptionKey: "That gift card belongs to another account."])
        }
        try await doc.reference.updateData(["ownerId": user.uid])
    }

    /// Create table locks (Flutter lock id: yyyy-MM-dd_tableN_HHmm).
    /// Throws if a table was just booked by someone else.
    func createTableLocks(lockIds: [String], tables: [Int], dateText: String, timeText: String) async throws {
        guard configured, let user = currentUser else {
            throw NSError(domain: "DN", code: 10, userInfo: [NSLocalizedDescriptionKey: "Sign in first so the reservation reaches Admin."])
        }
        let col = Firestore.firestore().collection("tableLocks")
        for (i, lockId) in lockIds.enumerated() {
            let existing = try await col.document(lockId).getDocument()
            if existing.exists, (existing.data()?["userId"] as? String) != user.uid {
                throw NSError(domain: "DN", code: 11, userInfo: [NSLocalizedDescriptionKey: "Table \(tables[i]) was just booked. Please choose another table."])
            }
        }
        for (i, lockId) in lockIds.enumerated() {
            try await col.document(lockId).setData([
                "tableNumber": tables[i], "tableNumbers": tables,
                "date": dateText, "time": timeText, "userId": user.uid,
                "createdAt": FieldValue.serverTimestamp()
            ])
        }
    }

    /// Submit a review (reviews collection, own uid, rating 1-5).
    func submitReview(rating: Int, comment: String, orderId: String) async throws {
        guard configured, let user = currentUser else {
            throw NSError(domain: "DN", code: 12, userInfo: [NSLocalizedDescriptionKey: "Sign in first to submit a review."])
        }
        _ = try await Firestore.firestore().collection("reviews").addDocument(data: [
            "userId": user.uid, "rating": rating, "comment": comment,
            "orderId": orderId, "createdAt": FieldValue.serverTimestamp(),
            "source": "ios_swiftui"
        ])
    }

    var currentUser: User? { configured ? Auth.auth().currentUser : nil }

    // MARK: Auth
    func signIn(email: String, password: String) async throws {
        guard configured else { throw NSError(domain: "DN", code: 1, userInfo: [NSLocalizedDescriptionKey: setupProblem]) }
        _ = try await Auth.auth().signIn(withEmail: email, password: password)
    }
    func createAccount(email: String, password: String) async throws {
        guard configured else { throw NSError(domain: "DN", code: 1, userInfo: [NSLocalizedDescriptionKey: setupProblem]) }
        _ = try await Auth.auth().createUser(withEmail: email, password: password)
    }
    func signInWithGoogle() async throws {
        guard configured else { throw NSError(domain: "DN", code: 1, userInfo: [NSLocalizedDescriptionKey: setupProblem]) }
        guard let clientId = FirebaseApp.app()?.options.clientID, !clientId.isEmpty else {
            throw NSError(domain: "DN", code: 2, userInfo: [NSLocalizedDescriptionKey: "CLIENT_ID missing in GoogleService-Info.plist. Re-download it after enabling Google sign-in."])
        }
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientId)
        guard let presenter = Self.topViewController() else {
            throw NSError(domain: "DN", code: 3, userInfo: [NSLocalizedDescriptionKey: "No screen available for Google sign-in."])
        }
        let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter)
        guard let idToken = result.user.idToken?.tokenString else {
            throw NSError(domain: "DN", code: 4, userInfo: [NSLocalizedDescriptionKey: "Google did not return an ID token."])
        }
        let credential = GoogleAuthProvider.credential(withIDToken: idToken,
                                                       accessToken: result.user.accessToken.tokenString)
        _ = try await Auth.auth().signIn(with: credential)
    }
    /// Facebook sign-in code is wired (OAuth -> Firebase credential).
    /// Gate: needs a Meta app id in Info.plist (FacebookAppID +
    /// fb<appid> URL scheme) and the Facebook provider enabled in
    /// Firebase Auth with that app id/secret. Until then this throws
    /// the exact setup message instead of pretending to work.
    func signInWithFacebook() async throws {
        guard configured else { throw NSError(domain: "DN", code: 1, userInfo: [NSLocalizedDescriptionKey: setupProblem]) }
        let appId = Bundle.main.object(forInfoDictionaryKey: "FacebookAppID") as? String ?? ""
        guard !appId.isEmpty, !appId.hasPrefix("REPLACE") else {
            throw NSError(domain: "DN", code: 13, userInfo: [NSLocalizedDescriptionKey: "Facebook setup pending: create a Meta app, add its App ID to Info.plist (FacebookAppID + fb URL scheme), and enable Facebook in Firebase Auth. Use Google or email meanwhile."])
        }
        let redirect = "fb\(appId)://authorize"
        var comps = URLComponents(string: "https://www.facebook.com/v19.0/dialog/oauth")!
        comps.queryItems = [
            URLQueryItem(name: "client_id", value: appId),
            URLQueryItem(name: "redirect_uri", value: redirect),
            URLQueryItem(name: "response_type", value: "token"),
            URLQueryItem(name: "scope", value: "public_profile,email")
        ]
        let callback = try await WebAuthSession.present(url: comps.url!, scheme: "fb\(appId)")
        let fragment = callback.fragment ?? ""
        let token = fragment.split(separator: "&").compactMap { pair -> String? in
            let kv = pair.split(separator: "=", maxSplits: 1)
            return kv.count == 2 && kv[0] == "access_token" ? String(kv[1]) : nil
        }.first
        guard let token, !token.isEmpty else {
            throw NSError(domain: "DN", code: 14, userInfo: [NSLocalizedDescriptionKey: "Facebook did not return an access token."])
        }
        let credential = FacebookAuthProvider.credential(withAccessToken: token)
        _ = try await Auth.auth().signIn(with: credential)
    }
    func signOut() throws {
        GIDSignIn.sharedInstance.signOut()
        if configured { try Auth.auth().signOut() }
    }
    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive }
        var vc = scene?.windows.first { $0.isKeyWindow }?.rootViewController
        while let presented = vc?.presentedViewController { vc = presented }
        return vc
    }

    // MARK: Live menu (menuItems, same collection as Flutter/Admin)
    private func watchMenu() {
        menuListener?.remove()
        menuListener = Firestore.firestore().collection("menuItems")
            .addSnapshotListener { [weak self] snap, error in
                Task { @MainActor in
                    if let error { self?.onError?("Menu load failed: \(error.localizedDescription)"); return }
                    let items = (snap?.documents ?? []).compactMap { Self.menuItem(id: $0.documentID, data: $0.data()) }
                    if !items.isEmpty { self?.onMenu?(items.sorted { $0.name < $1.name }) }
                }
            }
    }
    private static func menuItem(id: String, data: [String: Any]) -> MenuItem? {
        let name = data["name"] as? String ?? ""
        guard !name.isEmpty else { return nil }
        let price = (data["price"] as? NSNumber)?.doubleValue ?? Double(data["price"] as? String ?? "") ?? 0
        let inStock = data["inStock"] as? Bool ?? true
        let available = data["isAvailable"] as? Bool ?? true
        let image = data["imageUrl"] as? String ?? ""
        return MenuItem(id: id, name: name,
                        detail: data["description"] as? String ?? "",
                        price: price,
                        category: (data["category"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Menu",
                        imageURL: image.isEmpty ? nil : image,
                        isAvailable: inStock && available,
                        isPopular: (data["isPopular"] as? Bool) ?? (data["isRecommended"] as? Bool) ?? false,
                        isSpecialOffer: (data["hasOffer"] as? Bool) ?? false,
                        isVegetarian: data["isVegetarian"] as? Bool ?? true,
                        emoji: "🍛")
    }

    // MARK: Orders (orders collection, customerId, same fields as Flutter)
    private func watchOrders(uid: String?) {
        ordersListener?.remove(); ordersListener = nil
        guard configured, let uid else { return }
        ordersListener = Firestore.firestore().collection("orders")
            .whereField("customerId", isEqualTo: uid)
            .addSnapshotListener { [weak self] snap, error in
                Task { @MainActor in
                    if let error { self?.onError?("Orders load failed: \(error.localizedDescription)"); return }
                    let orders = (snap?.documents ?? []).compactMap { Self.order(id: $0.documentID, data: $0.data()) }
                        .sorted { $0.createdAt > $1.createdAt }
                    self?.onOrders?(orders)
                }
            }
    }
    private static func date(_ value: Any?) -> Date {
        if let ts = value as? Timestamp { return ts.dateValue() }
        if let n = value as? NSNumber { return Date(timeIntervalSince1970: n.doubleValue > 10_000_000_000 ? n.doubleValue / 1000 : n.doubleValue) }
        if let s = value as? String, let d = ISO8601DateFormatter().date(from: s) { return d }
        return Date()
    }
    private static func order(id: String, data: [String: Any]) -> Order? {
        let rawItems = data["items"] as? [[String: Any]] ?? []
        let items = rawItems.map { raw in
            OrderItem(name: raw["name"] as? String ?? "Item",
                      price: (raw["price"] as? NSNumber)?.doubleValue ?? 0,
                      quantity: (raw["quantity"] as? NSNumber)?.intValue ?? 1,
                      imageURL: (raw["imageUrl"] as? String).flatMap { $0.isEmpty ? nil : $0 })
        }
        let statusRaw = (data["status"] as? String ?? "pending").lowercased()
        let status: OrderStatus
        switch statusRaw {
        case "confirmed", "accepted": status = .confirmed
        case "preparing": status = .preparing
        case "ready", "readyforpickup", "ready_for_pickup": status = .readyForPickup
        case "completed": status = .completed
        case "cancelled", "canceled": status = .cancelled
        default: status = .pending
        }
        return Order(id: id,
                     branchId: data["branchId"] as? String ?? "cobblebank",
                     items: items,
                     total: (data["totalAmount"] as? NSNumber)?.doubleValue ?? (data["total"] as? NSNumber)?.doubleValue ?? 0,
                     status: status,
                     pickupTime: date(data["pickupTime"] ?? data["orderTime"]),
                     paymentMethod: data["paymentMethod"] as? String ?? "",
                     createdAt: date(data["orderTime"] ?? data["createdAt"]))
    }

    func placeOrder(_ data: [String: Any]) async throws -> String {
        guard configured, currentUser != nil else {
            throw NSError(domain: "DN", code: 5, userInfo: [NSLocalizedDescriptionKey: "Sign in first so the order reaches Admin."])
        }
        let ref = try await Firestore.firestore().collection("orders").addDocument(data: data)
        return ref.documentID
    }
    func placeReservation(_ data: [String: Any]) async throws -> String {
        guard configured, currentUser != nil else {
            throw NSError(domain: "DN", code: 6, userInfo: [NSLocalizedDescriptionKey: "Sign in first so the reservation reaches Admin."])
        }
        let ref = try await Firestore.firestore().collection("reservations").addDocument(data: data)
        return ref.documentID
    }

    // MARK: Profile + rewards (users + user_loyalty_data, same as Flutter)
    func loadProfile(uid: String) async {
        guard configured else { return }
        let db = Firestore.firestore()
        var name = "", mobile = "", points: Int? = nil, favourites: [String] = []
        if let doc = try? await db.collection("users").document(uid).getDocument(), let d = doc.data() {
            name = d["name"] as? String ?? d["displayName"] as? String ?? ""
            mobile = d["mobile"] as? String ?? d["phone"] as? String ?? d["customerPhone"] as? String ?? ""
            points = (d["rewardPoints"] as? NSNumber)?.intValue
            favourites = d["favourites"] as? [String] ?? []
        }
        if let doc = try? await db.collection("user_loyalty_data").document(uid).getDocument(), let d = doc.data(),
           let available = (d["availablePoints"] as? NSNumber)?.intValue {
            points = available
        }
        onProfile?(name, mobile, points, favourites)
    }
    func saveProfile(name: String, mobile: String, favourites: [String] = []) async {
        guard configured, let user = currentUser else { return }
        try? await Firestore.firestore().collection("users").document(user.uid).setData([
            "name": name, "mobile": mobile, "email": user.email ?? "",
            "favourites": favourites,
            "updatedAt": FieldValue.serverTimestamp()
        ], merge: true)
    }
}


/// Minimal ASWebAuthenticationSession presenter for Facebook OAuth.
@MainActor
final class WebAuthSession: NSObject, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?
    static func present(url: URL, scheme: String) async throws -> URL {
        let holder = WebAuthSession()
        return try await withCheckedThrowingContinuation { cont in
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: scheme) { callback, error in
                _ = holder // keep presentation provider alive
                if let callback { cont.resume(returning: callback) }
                else { cont.resume(throwing: error ?? NSError(domain: "DN", code: 15,
                    userInfo: [NSLocalizedDescriptionKey: "Facebook sign-in was cancelled."])) }
            }
            session.presentationContextProvider = holder
            session.prefersEphemeralWebBrowserSession = false
            holder.session = session
            session.start()
        }
    }
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive }
        return scene?.windows.first { $0.isKeyWindow } ?? ASPresentationAnchor()
    }
}
