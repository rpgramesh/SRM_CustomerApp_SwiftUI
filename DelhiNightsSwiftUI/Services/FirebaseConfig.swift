import Foundation

/// Same Firebase project as the Flutter app: delhinightsapps.
/// SAFE PLACEHOLDERS ONLY. Fill these from Firebase Console ->
/// Project settings -> Your apps -> iOS app (bundle id below).
/// Never put a Stripe secret key, service-account JSON or any server
/// secret in this file or in the app. Publishable/test keys only.
enum FirebaseConfig {
    static let projectId = "delhinightsapps"
    static let bundleId = "com.delhinights.restaurantapp.swiftui"
    static let apiKey = "REPLACE_WITH_IOS_API_KEY"
    static let appId = "REPLACE_WITH_IOS_APP_ID"
    static let authDomain = "delhinightsapps.firebaseapp.com"

    /// Existing shared payment server (Stripe TEST mode). Delhi routes only.
    static let paymentServerBase = "https://delhinights-payments.vercel.app/delhi"

    static var isConfigured: Bool {
        !apiKey.hasPrefix("REPLACE_") && !appId.hasPrefix("REPLACE_")
    }
}
