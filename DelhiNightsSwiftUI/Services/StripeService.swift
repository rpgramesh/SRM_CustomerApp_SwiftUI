import Foundation
import UIKit
import StripeCore
import StripePayments
import StripePaymentSheet

/// Real Stripe integration, TEST mode only, through the existing shared
/// payment server (delhinights-payments, Delhi tenant). The server holds
/// the secret key, creates the PaymentIntent + ephemeral key, and is
/// asked to verify the PaymentIntent before any order / reservation /
/// gift card is written as paid. No secret or live key ever reaches
/// this app: the publishable key comes from GET /delhi/config and is
/// rejected unless it is a pk_test_ key in test mode.
struct StripeSheetData {
    let clientSecret: String
    let ephemeralKeySecret: String?
    let customerId: String?
    let paymentIntentId: String
    let amountCents: Int
    let reference: String
}

struct SavedCardRecord: Identifiable, Hashable {
    let id: String
    let brand: String
    let last4: String
    let expMonth: Int
    let expYear: Int
    let isDefault: Bool
    var label: String {
        "\(brand.capitalized) ···· \(last4)" + (isDefault ? " · Default" : "")
    }
}

@MainActor
final class StripeService {
    static let shared = StripeService()
    private init() {}

    private var base: String { FirebaseConfig.paymentServerBase }

    nonisolated private func fail(_ message: String) -> NSError {
        NSError(domain: "DNStripe", code: 1,
                userInfo: [NSLocalizedDescriptionKey: message])
    }

    /// Publishable key from the server, test mode enforced.
    func configurePublishableKey() async throws {
        let json = try await request(path: "/config", method: "GET")
        guard let key = json["publishableKey"] as? String,
              key.hasPrefix("pk_test_"),
              (json["mode"] as? String) == "test" else {
            throw fail("Stripe test mode is not configured on the payment server. No payment was taken.")
        }
        STPAPIClient.shared.publishableKey = key
    }

    /// Create a PaymentIntent on the server and build the PaymentSheet.
    /// Signed-in customers get customer + ephemeral key, so PaymentSheet
    /// shows their saved cards and can save a new card for next time.
    func makePaymentSheet(amountCents: Int,
                          orderId: String? = nil,
                          reservationId: String? = nil,
                          giftCardCode: String? = nil,
                          branchId: String,
                          email: String,
                          name: String) async throws -> (PaymentSheet, StripeSheetData) {
        guard amountCents >= 50 else {
            throw fail("Stripe minimum is A$0.50. Use Pay at Counter for this total.")
        }
        try await configurePublishableKey()
        var body: [String: Any] = [
            "amount": amountCents,
            "currency": "aud",
            "branchId": branchId,
            "customer_email": email,
            "customer_name": name,
            "metadata": ["source": "ios_swiftui"]
        ]
        if let orderId { body["orderId"] = orderId }
        if let reservationId { body["reservationId"] = reservationId }
        if let giftCardCode { body["giftCardCode"] = giftCardCode }
        let json = try await request(path: "/create-payment-sheet", method: "POST",
                                     body: body, idempotencyKey: UUID().uuidString)
        guard let clientSecret = json["paymentIntent"] as? String,
              let intentId = Self.paymentIntentId(fromClientSecret: clientSecret) else {
            throw fail("Payment server did not return a payment. No payment was taken.")
        }
        let data = StripeSheetData(
            clientSecret: clientSecret,
            ephemeralKeySecret: json["ephemeralKey"] as? String,
            customerId: json["customer"] as? String,
            paymentIntentId: intentId,
            amountCents: amountCents,
            reference: orderId ?? reservationId ?? giftCardCode ?? intentId)
        return (sheet(clientSecret: clientSecret, data: data), data)
    }

    /// SetupIntent sheet for adding a saved card without a charge.
    func makeSetupSheet() async throws -> PaymentSheet {
        try await configurePublishableKey()
        let json = try await request(path: "/setup-intent", method: "POST", body: [:])
        guard let clientSecret = json["client_secret"] as? String else {
            throw fail("Payment server did not return a setup. No card was saved.")
        }
        // Saved cards list endpoint also creates/returns the Stripe
        // customer implicitly; fetch cards first so the customer exists.
        _ = try? await savedCards()
        var configuration = PaymentSheet.Configuration()
        configuration.merchantDisplayName = "Delhi Nights"
        configuration.allowsDelayedPaymentMethods = false
        return PaymentSheet(setupIntentClientSecret: clientSecret,
                            configuration: configuration)
    }

    private func sheet(clientSecret: String, data: StripeSheetData) -> PaymentSheet {
        var configuration = PaymentSheet.Configuration()
        configuration.merchantDisplayName = "Delhi Nights"
        configuration.allowsDelayedPaymentMethods = false
        if let customerId = data.customerId, let ephemeral = data.ephemeralKeySecret {
            configuration.customer = .init(id: customerId, ephemeralKeySecret: ephemeral)
        }
        return PaymentSheet(paymentIntentClientSecret: clientSecret,
                            configuration: configuration)
    }

    /// Pay with a selected saved card. The server creates the
    /// PaymentIntent with that owned payment method attached; the SDK
    /// confirms it here (bank authentication presented if required).
    /// Caller still verifies on the server before writing paid.
    func payWithSavedCard(cardId: String,
                          amountCents: Int,
                          orderId: String,
                          branchId: String,
                          email: String,
                          name: String) async throws -> StripeSheetData {
        guard amountCents >= 50 else {
            throw fail("Stripe minimum is A$0.50. Use Pay at Counter for this total.")
        }
        try await configurePublishableKey()
        let body: [String: Any] = [
            "amount": amountCents,
            "currency": "aud",
            "orderId": orderId,
            "branchId": branchId,
            "customer_email": email,
            "customer_name": name,
            "paymentMethodId": cardId,
            "metadata": ["source": "ios_swiftui_saved_card"]
        ]
        let json = try await request(path: "/payment-intents", method: "POST",
                                     body: body, idempotencyKey: UUID().uuidString)
        guard let clientSecret = json["client_secret"] as? String,
              let intentId = Self.paymentIntentId(fromClientSecret: clientSecret) else {
            throw fail("Payment server did not return a payment. No payment was taken.")
        }
        let data = StripeSheetData(clientSecret: clientSecret,
                                   ephemeralKeySecret: nil,
                                   customerId: json["customer"] as? String,
                                   paymentIntentId: intentId,
                                   amountCents: amountCents,
                                   reference: orderId)
        let params = STPPaymentIntentParams(clientSecret: clientSecret)
        params.paymentMethodId = cardId
        let context = StripeAuthContext()
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            STPPaymentHandler.shared().confirmPayment(params, with: context) { status, _, error in
                switch status {
                case .succeeded:
                    continuation.resume()
                case .canceled:
                    continuation.resume(throwing: self.fail(
                        "Payment cancelled. Nothing was charged and your cart is kept."))
                case .failed:
                    continuation.resume(throwing: self.fail(
                        "Payment failed: \(error?.localizedDescription ?? "card declined"). Nothing was charged."))
                @unknown default:
                    continuation.resume(throwing: self.fail(
                        "Payment could not be completed. Nothing was charged."))
                }
            }
        }
        return data
    }

    /// Server-side verification: the order is only written as paid when
    /// the server confirms this PaymentIntent succeeded for the exact
    /// amount, currency and reference. A client callback alone is
    /// never trusted.
    func verifyPaid(_ data: StripeSheetData, expectOrderId: String? = nil) async throws {
        let json = try await request(path: "/payment-intent/\(data.paymentIntentId)",
                                     method: "GET")
        let paid = (json["paid"] as? Bool) ?? false
        let status = json["status"] as? String ?? ""
        let amount = (json["amountTotal"] as? NSNumber)?.intValue ?? -1
        let received = (json["amountReceived"] as? NSNumber)?.intValue ?? -1
        let currency = (json["currency"] as? String ?? "").lowercased()
        guard paid, status == "succeeded",
              amount == data.amountCents, received == data.amountCents,
              currency == "aud" else {
            throw fail("Payment could not be verified on the server (status \(status)). The order was not marked paid.")
        }
        if let expectOrderId, let serverOrderId = json["orderId"] as? String,
           serverOrderId != expectOrderId {
            throw fail("Payment reference mismatch. The order was not marked paid.")
        }
    }

    // MARK: Saved cards (server, signed-in only)

    func savedCards() async throws -> [SavedCardRecord] {
        let json = try await request(path: "/saved-cards", method: "GET")
        let rows = json["cards"] as? [[String: Any]] ?? []
        return rows.compactMap { row in
            guard let id = row["id"] as? String else { return nil }
            return SavedCardRecord(
                id: id,
                brand: row["brand"] as? String ?? "card",
                last4: row["last4"] as? String ?? "",
                expMonth: (row["expMonth"] as? NSNumber)?.intValue ?? 0,
                expYear: (row["expYear"] as? NSNumber)?.intValue ?? 0,
                isDefault: (row["isDefault"] as? Bool) ?? false)
        }
    }

    func setDefaultCard(_ id: String) async throws {
        _ = try await request(path: "/saved-cards/default", method: "POST",
                              body: ["paymentMethodId": id])
    }

    func deleteCard(_ id: String) async throws {
        _ = try await request(path: "/saved-cards/\(id)", method: "DELETE")
    }

    static func paymentIntentId(fromClientSecret secret: String) -> String? {
        // pi_..._secret_...
        guard secret.hasPrefix("pi_"),
              let range = secret.range(of: "_secret_") else { return nil }
        return String(secret[..<range.lowerBound])
    }

    // MARK: HTTP

    private func request(path: String, method: String,
                         body: [String: Any]? = nil,
                         idempotencyKey: String? = nil) async throws -> [String: Any] {
        guard let url = URL(string: base + path) else {
            throw fail("Payment server address is invalid.")
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = await FirebaseService.shared.idToken() {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let idempotencyKey {
            req.setValue(idempotencyKey, forHTTPHeaderField: "Idempotency-Key")
        }
        if let body {
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await URLSession.shared.data(for: req)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw fail(json["error"] as? String
                       ?? "Payment server error (\(status)). No payment was taken.")
        }
        return json
    }
}

/// Firestore-style document id generated before payment, so the
/// Stripe metadata reference and the Admin document are the same id.
enum FirestoreDocId {
    static func make() -> String {
        let chars = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789")
        return String((0..<20).map { _ in chars.randomElement()! })
    }
}

/// Presents bank authentication (3D Secure) for saved-card payments.
@MainActor
final class StripeAuthContext: NSObject, STPAuthenticationContext {
    func authenticationPresentingViewController() -> UIViewController {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first { $0.isKeyWindow }
            ?? scenes.first?.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top ?? UIViewController()
    }
}
