# SRM_CustomerApp_SwiftUI - Delhi Nights iPhone (SwiftUI)

Native SwiftUI clone of the Flutter Delhi Nights Customer app
(`rpgramesh/SRM_CustomerApp`), for iPhone. Same brand: cream `#F7F3EF`,
dark green `#173D2A`, gold `#C9A227`. **Pickup only** - delivery stays
disabled, same as Flutter. Same Firebase project: `delhinightsapps`.

This is a trial build to judge native look, animation and 3D feel.
It is NOT yet full parity - see `PARITY.md` for done vs pending, honestly.

## What works in this build

- Animated splash (3D rotating coin, rising gold particles, gold bar)
- Menu: branch selector (Cobblebank / Truganina / Hoppers Crossing,
  saved on device), search, category chips, Popular rail, 3D tilt dish
  cards (drag a card), favourites, sold-out state, quantity steppers
- Pickup bag: one card, promo code, subtotal / promo / FREE pickup / total,
  rewards estimate (1 pt per A$1, 200 pts = A$10)
- Checkout: name/mobile, pickup time, Pay at Counter, order success
- Orders: status timeline Placed -> Done, reorder into pickup bag
- Reserve: date/time, guests 1-8, duration, Pay at Counter / Pay Now
- Offers: special deals cards + promo codes
- Voice: real iOS speech recognition, rule-based (no AI key, no cost) -
  say "add butter chicken" or "reorder my last order"
- More: Rewards Wallet, account details, gift/referral/reviews rows
- Cart, orders, favourites and profile persist across relaunch
- Sample menu is labelled in the app until Firebase config is added

## Run it on your Mac / iPhone (step by step)

1. Clone: `git clone https://github.com/rpgramesh/SRM_CustomerApp_SwiftUI.git`
2. Open `DelhiNightsSwiftUI.xcodeproj` in Xcode.
3. Select the `DelhiNightsSwiftUI` target -> Signing & Capabilities ->
   choose your Team (free Apple ID team works for your own iPhone).
4. Bundle ID is `com.delhinights.restaurantapp.swiftui` so it can sit
   beside the Flutter app. Change it later for App Store if needed.
5. This project is iOS-only (iPhone). At the top of Xcode choose an
   iPhone Simulator (for example iPhone 16) or your plugged-in iPhone -
   do NOT choose My Mac. Then press Run (Cmd+R).
   First time: iPhone Settings -> General -> VPN & Device Management ->
   trust your developer certificate.
6. Allow Microphone + Speech Recognition when Voice asks.
7. Send a short screen recording of splash, menu tilt, bag and voice -
   a screenshot cannot judge animation.

No packages to install for this build. iOS 17+.

## Connect the live Firebase menu (next step)

1. Firebase Console -> project `delhinightsapps` -> Add app -> iOS.
2. Bundle ID: `com.delhinights.restaurantapp.swiftui`
3. Copy the API key + App ID into
   `DelhiNightsSwiftUI/Services/FirebaseConfig.swift`
   (replace the two `REPLACE_...` placeholders).
4. Run again. The app reads the live `menuItems` collection over
   Firestore REST and the "Sample menu" note disappears.

Never put a Stripe secret key, service-account JSON or server secret in
this repo or the app. Card payment stays on the existing Stripe TEST
server (`delhinights-payments.vercel.app/delhi`) - native Stripe iOS SDK
wiring is a later phase, Pay at Counter works now. No live money.

## Logo / icon

Copy `assets/images/delhinightslogo.png` from the Flutter repo into an
asset catalog here and replace the splash coin + set AppIcon. Not copied
yet because this build was prepared without the binary asset.

## Structure

- `DelhiNightsSwiftUI/DelhiNightsApp.swift` - app + 6 tabs + floating bag bar
- `Views/` - Splash, Home/Menu, Cart/Checkout, Reserve/Offers/Orders, Voice/More
- `Models/Models.swift` - Branch, MenuItem, Cart, Order, sample data (labelled)
- `Services/AppStore.swift` - state, cart, promo, rewards, persistence
- `Services/FirestoreREST.swift` - live menu reader, defensive parsing
- `Services/FirebaseConfig.swift` - placeholders only, safe to commit
- `Theme/Theme.swift` - colours, 3D tilt, cards, tiny icons

## 1 Jan 2027 parity update

Header/bottom bar/segment/categories/Special Offers/Popular/Cart/Rewards-Gift-Promo/Secure Payment/success-review/Reorder/More now match the Flutter screenshots. Pickup total never adds delivery fee or tax (GST included). Sample menu/account/order history are labelled in the app until Firebase iOS config, sign-in, Firestore writes and Stripe native wiring are done.
