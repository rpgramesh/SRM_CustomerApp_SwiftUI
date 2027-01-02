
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
    private var loyaltyListener: ListenerRegistration?
    private var referralsListener: ListenerRegistration?
    private var reservationsListener: ListenerRegistration?
    private var promoUsageListener: ListenerRegistration?
    private var ordersByUserListener: ListenerRegistration?
    private var ordersByCustomer: [Order] = []
    private var ordersByUser: [Order] = []
    var onUser: (@MainActor (User?) -> Void)?
    var onMenu: (@MainActor ([MenuItem]) -> Void)?
    var onOrders: (@MainActor ([Order]) -> Void)?
    var onProfile: (@MainActor (_ name: String, _ mobile: String, _ points: Int?, _ favourites: [String]) -> Void)?
    var onError: (@MainActor (String) -> Void)?
    var onStore: (@MainActor (StoreSettings) -> Void)?
    var onTables: (@MainActor ([RestaurantTable]) -> Void)?
    var onPromos: (@MainActor ([Promo]) -> Void)?
    var onDeals: (@MainActor ([SpecialDeal]) -> Void)?
    var onGiftBalance: (@MainActor (Double) -> Void)?
    var onLockedTables: (@MainActor (Set<String>) -> Void)?
    var onNotifications: (@MainActor ([AppNotification]) -> Void)?
    var onLoyaltyHistory: (@MainActor ([LoyaltyEntry]) -> Void)?
    var onGiftCards: (@MainActor ([GiftCardRecord]) -> Void)?
    var onReferrals: (@MainActor ([ReferralRecord]) -> Void)?
    var onReservations: (@MainActor ([ReservationRecord]) -> Void)?
    var onPromoUsage: (@MainActor ([PromoUsage]) -> Void)?
    var onSettings: (@MainActor ([String: Bool]) -> Void)?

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
                self?.watchProfileData(uid: user?.uid)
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
                    let expiry = Self.optionalDate(d["validUntil"] ?? d["expiryDate"] ?? d["expiresAt"])
                    if let expiry, expiry < Date() { return nil }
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
                                 maxDiscount: (d["maxDiscountAmount"] as? NSNumber)?.doubleValue ?? 0,
                                 validUntil: expiry)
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
        guard configured, let uid else { onGiftCards?([]); onGiftBalance?(0); return }
        giftListener = Firestore.firestore().collection("gift_cards")
            .whereField("ownerId", isEqualTo: uid)
            .addSnapshotListener { [weak self] snap, _ in
                let cards = (snap?.documents ?? []).map { doc -> GiftCardRecord in
                    let d = doc.data()
                    return GiftCardRecord(id: doc.documentID,
                        code: d["code"] as? String ?? doc.documentID,
                        title: d["title"] as? String ?? "Delhi Nights Gift Card",
                        balance: max(0, (d["balance"] as? NSNumber)?.doubleValue ?? 0),
                        initialBalance: (d["initialBalance"] as? NSNumber)?.doubleValue ?? (d["balance"] as? NSNumber)?.doubleValue ?? 0,
                        expiresAt: Self.optionalDate(d["expiresAt"] ?? d["expiryDate"]))
                }.sorted { $0.balance > $1.balance }
                Task { @MainActor in
                    self?.onGiftCards?(cards)
                    self?.onGiftBalance?(cards.reduce(0) { $0 + $1.balance })
                }
            }
    }
    private func watchNotifications(uid: String?) {
        notificationsListener?.remove(); notificationsListener = nil
        guard configured, let uid else { onNotifications?([]); return }
        notificationsListener = Firestore.firestore().collection("notifications")
            .whereField("audience", isEqualTo: "customer")
            .addSnapshotListener { [weak self] snap, _ in
                let items = (snap?.documents ?? []).compactMap { doc -> AppNotification? in
                    let d = doc.data()
                    if let owner = d["userId"] as? String, !owner.isEmpty, owner != uid { return nil }
                    let title = d["title"] as? String ?? ""
                    guard !title.isEmpty else { return nil }
                    let readBy = d["readBy"] as? [String] ?? []
                    return AppNotification(id: doc.documentID, title: title,
                        body: d["body"] as? String ?? d["message"] as? String ?? "",
                        type: d["type"] as? String ?? "",
                        orderId: d["orderId"] as? String,
                        isRead: readBy.contains(uid) || (d["isRead"] as? Bool ?? false),
                        createdAt: Self.optionalDate(d["createdAt"] ?? d["sentAt"]))
                }.sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
                Task { @MainActor in self?.onNotifications?(items) }
            }
    }

    /// Loyalty history, referrals, reservations, promo usage (Flutter collections).
    private func watchProfileData(uid: String?) {
        loyaltyListener?.remove(); referralsListener?.remove()
        reservationsListener?.remove(); promoUsageListener?.remove()
        loyaltyListener = nil; referralsListener = nil
        reservationsListener = nil; promoUsageListener = nil
        guard configured, let uid else {
            onLoyaltyHistory?([]); onReferrals?([]); onReservations?([]); onPromoUsage?([])
            return
        }
        let db = Firestore.firestore()
        loyaltyListener = db.collection("loyalty_points")
            .whereField("userId", isEqualTo: uid)
            .addSnapshotListener { [weak self] snap, _ in
                let entries = (snap?.documents ?? []).map { doc -> LoyaltyEntry in
                    let d = doc.data()
                    return LoyaltyEntry(id: doc.documentID,
                        points: (d["points"] as? NSNumber)?.intValue ?? 0,
                        description: d["description"] as? String ?? "Points",
                        source: d["source"] as? String ?? "",
                        createdAt: Self.date(d["createdAt"]))
                }.sorted { $0.createdAt > $1.createdAt }
                Task { @MainActor in self?.onLoyaltyHistory?(entries) }
            }
        referralsListener = db.collection("referrals")
            .whereField("referrerId", isEqualTo: uid)
            .addSnapshotListener { [weak self] snap, _ in
                let items = (snap?.documents ?? []).map { doc -> ReferralRecord in
                    let d = doc.data()
                    return ReferralRecord(id: doc.documentID,
                        friendName: d["friendName"] as? String ?? "Friend",
                        status: d["status"] as? String ?? "pending",
                        createdAt: Self.optionalDate(d["createdAt"]))
                }.sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
                Task { @MainActor in self?.onReferrals?(items) }
            }
        reservationsListener = db.collection("reservations")
            .whereField("userId", isEqualTo: uid)
            .addSnapshotListener { [weak self] snap, _ in
                let items = (snap?.documents ?? []).map { doc -> ReservationRecord in
                    let d = doc.data()
                    let tables = (d["tableNumbers"] as? [NSNumber])?.map(\.intValue)
                        ?? ((d["tableNumber"] as? NSNumber).map { [$0.intValue] } ?? [])
                    let rawItems = d["items"] as? [[String: Any]] ?? []
                    return ReservationRecord(id: doc.documentID,
                        status: d["status"] as? String ?? "pending",
                        tableNumbers: tables,
                        partySize: (d["partySize"] as? NSNumber)?.intValue ?? 0,
                        dateText: d["date"] as? String ?? "",
                        timeText: d["time"] as? String ?? "",
                        durationMinutes: (d["durationMinutes"] as? NSNumber)?.intValue ?? 90,
                        items: rawItems.map { raw in
                            OrderItem(name: raw["name"] as? String ?? "Item",
                                      price: (raw["price"] as? NSNumber)?.doubleValue ?? ((raw["total"] as? NSNumber)?.doubleValue ?? 0),
                                      quantity: (raw["quantity"] as? NSNumber)?.intValue ?? 1,
                                      imageURL: (raw["imageUrl"] as? String ?? raw["image"] as? String).flatMap { $0.isEmpty ? nil : $0 })
                        },
                        total: (d["payableTotal"] as? NSNumber)?.doubleValue ?? (d["itemsTotal"] as? NSNumber)?.doubleValue ?? 0,
                        paymentMethod: d["paymentMethod"] as? String ?? "",
                        paymentStatus: d["paymentStatus"] as? String ?? "",
                        createdAt: Self.date(d["createdAt"] ?? d["reservationAt"]))
                }.sorted { $0.createdAt > $1.createdAt }
                Task { @MainActor in self?.onReservations?(items) }
            }
        promoUsageListener = db.collection("user_promo_usage")
            .whereField("userId", isEqualTo: uid)
            .addSnapshotListener { [weak self] snap, _ in
                let items = (snap?.documents ?? []).map { doc -> PromoUsage in
                    let d = doc.data()
                    return PromoUsage(id: doc.documentID,
                        code: d["promoCode"] as? String ?? d["code"] as? String ?? "",
                        usedAt: Self.optionalDate(d["usedAt"] ?? d["createdAt"]),
                        discountAmount: (d["discountAmount"] as? NSNumber)?.doubleValue ?? (d["discount"] as? NSNumber)?.doubleValue ?? 0,
                        orderAmount: (d["orderAmount"] as? NSNumber)?.doubleValue ?? (d["totalAmount"] as? NSNumber)?.doubleValue ?? 0)
                }.filter { !$0.code.isEmpty }
                 .sorted { ($0.usedAt ?? .distantPast) > ($1.usedAt ?? .distantPast) }
                Task { @MainActor in self?.onPromoUsage?(items) }
            }
    }

    func markNotificationRead(id: String) async {
        guard configured, let user = currentUser else { return }
        try? await Firestore.firestore().collection("notifications").document(id)
            .updateData(["readBy": FieldValue.arrayUnion([user.uid])])
    }
    func saveSettings(_ settings: [String: Bool]) async {
        guard configured, let user = currentUser else { return }
        try? await Firestore.firestore().collection("users").document(user.uid)
            .setData(["settings": settings, "updatedAt": FieldValue.serverTimestamp()], merge: true)
    }
    func sendPasswordReset() async throws {
        guard configured, let email = currentUser?.email, !email.isEmpty else {
            throw NSError(domain: "DN", code: 16, userInfo: [NSLocalizedDescriptionKey: "Sign in with email first to reset the password."])
        }
        try await Auth.auth().sendPasswordReset(withEmail: email)
    }
    nonisolated static func memberId(uid: String) -> String {
        "DN" + String(uid.prefix(8)).uppercased()
    }
    /// Publish referral lookup (referral_codes/{code}), same as Flutter.
    func ensureReferralCode(name: String) async {
        guard configured, let user = currentUser else { return }
        let code = Self.memberId(uid: user.uid)
        try? await Firestore.firestore().collection("referral_codes").document(code).setData([
            "code": code, "referrerId": user.uid,
            "referrerName": name.isEmpty ? "Friend" : name,
            "updatedAt": FieldValue.serverTimestamp()
        ], merge: true)
    }
    func applyReferralCode(_ rawCode: String, friendName: String) async throws -> String {
        guard configured, let user = currentUser else {
            throw NSError(domain: "DN", code: 17, userInfo: [NSLocalizedDescriptionKey: "Sign in first to use a referral code."])
        }
        let code = rawCode.trimmingCharacters(in: .whitespaces).uppercased()
        guard !code.isEmpty else {
            throw NSError(domain: "DN", code: 18, userInfo: [NSLocalizedDescriptionKey: "Enter a referral code."])
        }
        guard code != Self.memberId(uid: user.uid) else {
            throw NSError(domain: "DN", code: 19, userInfo: [NSLocalizedDescriptionKey: "You cannot use your own referral code."])
        }
        let db = Firestore.firestore()
        let codeDoc = try await db.collection("referral_codes").document(code).getDocument()
        guard codeDoc.exists, let referrerId = codeDoc.data()?["referrerId"] as? String, !referrerId.isEmpty else {
            throw NSError(domain: "DN", code: 20, userInfo: [NSLocalizedDescriptionKey: "Referral code not found."])
        }
        let referralRef = db.collection("referrals").document(user.uid)
        if try await referralRef.getDocument().exists {
            throw NSError(domain: "DN", code: 21, userInfo: [NSLocalizedDescriptionKey: "Referral code already applied."])
        }
        try await referralRef.setData([
            "referrerId": referrerId,
            "referrerName": codeDoc.data()?["referrerName"] as? String ?? "Friend",
            "friendId": user.uid,
            "friendName": friendName.isEmpty ? "Customer" : friendName,
            "friendEmail": user.email ?? "",
            "code": code, "status": "pending",
            "referrerClaimed": false, "friendClaimed": false,
            "createdAt": FieldValue.serverTimestamp()
        ])
        return "Referral applied. You get 100 points after your first paid order."
    }

    /// Claim a gift card by code (rules: unowned card -> own uid only).
    func claimGiftCard(code: String) async throws {
        guard configured, let user = currentUser else {
            throw NSError(domain: "DN", code: 7, userInfo: [NSLocalizedDescriptionKey: "Sign in first to claim a gift card."])
        }
        let clean = code.trimmingCharacters(in: .whitespaces).uppercased()
        guard !clean.isEmpty else {
            throw NSError(domain: "DN", code: 8, userInfo: [NSLocalizedDescriptionKey: "Enter a gift card code."])
        }
        let col = Firestore.firestore().collection("gift_cards")
        // Rules-shaped queries only: unclaimed card, or already own card.
        let unclaimed = try await col.whereField("code", isEqualTo: clean)
            .whereField("ownerId", isEqualTo: "").getDocuments()
        if let doc = unclaimed.documents.first {
            try await doc.reference.updateData(["ownerId": user.uid])
            return
        }
        let own = try await col.whereField("code", isEqualTo: clean)
            .whereField("ownerId", isEqualTo: user.uid).getDocuments()
        if !own.documents.isEmpty {
            throw NSError(domain: "DN", code: 9, userInfo: [NSLocalizedDescriptionKey: "That gift card is already on your account."])
        }
        throw NSError(domain: "DN", code: 8, userInfo: [NSLocalizedDescriptionKey: "Gift card code not found, or already claimed by another account."])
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
        ordersByUserListener?.remove(); ordersByUserListener = nil
        ordersByCustomer = []; ordersByUser = []
        guard configured, let uid else { return }
        func emit() {
            var byId: [String: Order] = [:]
            for order in ordersByCustomer + ordersByUser { byId[order.id] = order }
            onOrders?(byId.values.sorted { $0.createdAt > $1.createdAt })
        }
        // Flutter writes customerId in SwiftUI and userId in some Flutter flows.
        ordersListener = Firestore.firestore().collection("orders")
            .whereField("customerId", isEqualTo: uid)
            .addSnapshotListener { [weak self] snap, error in
                Task { @MainActor in
                    guard let self else { return }
                    if let error { self.onError?("Orders load failed: \(error.localizedDescription)"); return }
                    self.ordersByCustomer = (snap?.documents ?? []).compactMap { Self.order(id: $0.documentID, data: $0.data()) }
                    emit()
                }
            }
        ordersByUserListener = Firestore.firestore().collection("orders")
            .whereField("userId", isEqualTo: uid)
            .addSnapshotListener { [weak self] snap, _ in
                Task { @MainActor in
                    guard let self else { return }
                    self.ordersByUser = (snap?.documents ?? []).compactMap { Self.order(id: $0.documentID, data: $0.data()) }
                    emit()
                }
            }
    }
    private static func optionalDate(_ value: Any?) -> Date? {
        if value == nil { return nil }
        if let ts = value as? Timestamp { return ts.dateValue() }
        if let n = value as? NSNumber {
            let v = n.doubleValue
            guard v > 0 else { return nil }
            return Date(timeIntervalSince1970: v > 10_000_000_000 ? v / 1000 : v)
        }
        if let s = value as? String {
            if let d = ISO8601DateFormatter().date(from: s) { return d }
            let fmt = DateFormatter(); fmt.dateFormat = "yyyy-MM-dd"
            return fmt.date(from: s)
        }
        return nil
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
                     createdAt: date(data["orderTime"] ?? data["createdAt"]),
                     paymentStatus: data["paymentStatus"] as? String ?? "",
                     promoCode: data["promoCode"] as? String ?? "",
                     subtotal: (data["subtotal"] as? NSNumber)?.doubleValue ?? 0,
                     discountAmount: (data["discountAmount"] as? NSNumber)?.doubleValue
                        ?? (data["promoDiscount"] as? NSNumber)?.doubleValue ?? 0)
    }

    /// Firebase ID token for the payment server (saved cards, sheet).
    func idToken() async -> String? {
        guard configured, let user = currentUser else { return nil }
        return try? await user.getIDToken()
    }
    /// Order write. When an id is given (Stripe flow) it is the exact
    /// orderId already sent to the payment server as metadata, so the
    /// verified PaymentIntent and the Admin order share one reference.
    func placeOrder(_ data: [String: Any], id: String? = nil) async throws -> String {
        guard configured, currentUser != nil else {
            throw NSError(domain: "DN", code: 5, userInfo: [NSLocalizedDescriptionKey: "Sign in first so the order reaches Admin."])
        }
        if let id {
            try await Firestore.firestore().collection("orders").document(id).setData(data)
            return id
        }
        let ref = try await Firestore.firestore().collection("orders").addDocument(data: data)
        return ref.documentID
    }
    func placeReservation(_ data: [String: Any], id: String? = nil) async throws -> String {
        guard configured, currentUser != nil else {
            throw NSError(domain: "DN", code: 6, userInfo: [NSLocalizedDescriptionKey: "Sign in first so the reservation reaches Admin."])
        }
        if let id {
            try await Firestore.firestore().collection("reservations").document(id).setData(data)
            return id
        }
        let ref = try await Firestore.firestore().collection("reservations").addDocument(data: data)
        return ref.documentID
    }
    /// Gift card created only after server-verified Stripe payment.
    /// Fields match the gift_cards rules shape (source buy + PI id).
    func createGiftCard(_ data: [String: Any], id: String) async throws {
        guard configured, currentUser != nil else {
            throw NSError(domain: "DN", code: 20, userInfo: [NSLocalizedDescriptionKey: "Sign in first to buy a gift card."])
        }
        try await Firestore.firestore().collection("gift_cards").document(id).setData(data)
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
            if let raw = d["settings"] as? [String: Any] {
                onSettings?(raw.compactMapValues { $0 as? Bool })
            }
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
