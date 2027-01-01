
import Foundation
import UIKit
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import GoogleSignIn

/// Firebase integration for the SAME project as Flutter: delhinightsapps.
/// Live only when a real GoogleService-Info.plist for this bundle id
/// (com.delhinights.restaurantapp.swiftui) is in the app bundle.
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
    var onUser: ((User?) -> Void)?
    var onMenu: (([MenuItem]) -> Void)?
    var onOrders: (([Order]) -> Void)?
    var onProfile: ((_ name: String, _ mobile: String, _ points: Int?) -> Void)?
    var onError: ((String) -> Void)?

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
            setupProblem = "Add the real GoogleService-Info.plist for bundle com.delhinights.restaurantapp.swiftui from Firebase Console delhinightsapps."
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
                if let user { await self?.loadProfile(uid: user.uid) }
            }
        }
        watchMenu()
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
        var name = "", mobile = "", points: Int? = nil
        if let doc = try? await db.collection("users").document(uid).getDocument(), let d = doc.data() {
            name = d["name"] as? String ?? d["displayName"] as? String ?? ""
            mobile = d["mobile"] as? String ?? d["phone"] as? String ?? d["customerPhone"] as? String ?? ""
            points = (d["rewardPoints"] as? NSNumber)?.intValue
        }
        if let doc = try? await db.collection("user_loyalty_data").document(uid).getDocument(), let d = doc.data(),
           let available = (d["availablePoints"] as? NSNumber)?.intValue {
            points = available
        }
        onProfile?(name, mobile, points)
    }
    func saveProfile(name: String, mobile: String) async {
        guard configured, let user = currentUser else { return }
        try? await Firestore.firestore().collection("users").document(user.uid).setData([
            "name": name, "mobile": mobile, "email": user.email ?? "",
            "updatedAt": FieldValue.serverTimestamp()
        ], merge: true)
    }
}
