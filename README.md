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
4. Bundle ID is `com.delhinights.restaurantapp` so it can sit
   beside the Flutter app. Change it later for App Store if needed.
5. This project is iOS-only (iPhone). At the top of Xcode choose an
   iPhone Simulator (for example iPhone 16) or your plugged-in iPhone -
   do NOT choose My Mac. Then press Run (Cmd+R).
   First time: iPhone Settings -> General -> VPN & Device Management ->
   trust your developer certificate.
6. Allow Microphone + Speech Recognition when Voice asks.
7. Send a short screen recording of splash, menu tilt, bag and voice -
   a screenshot cannot judge animation.

First open resolves Swift packages automatically (Firebase Auth/Firestore/Core + GoogleSignIn). iOS 17+. Keep internet on for the first package download.

## Firebase integration (delhinightsapps) - setup steps

Code is wired: Firebase Auth (Google + email/password), Firestore live
`menuItems` listener, signed-in customer `orders` listener
(`customerId` == uid), order + reservation writes with the same field
names Flutter/Admin use, profile in `users/{uid}`, rewards from
`user_loyalty_data/{uid}` (`availablePoints`). It activates only with
the REAL plist for this bundle id. The old Flutter iOS plist cannot be
reused: its bundle id is `com.example.restaurantApp` and it has no
CLIENT_ID, so Google sign-in would fail.

One-time setup (Ramesh, 5 minutes):

1. Firebase Console -> project `delhinightsapps` -> Project settings ->
   Your apps -> Add app -> iOS.
2. Apple bundle ID: `com.delhinights.restaurantapp`
   App nickname: Delhi Nights SwiftUI. Register app.
3. Download `GoogleService-Info.plist`.
4. `DelhiNightsSwiftUI/GoogleService-Info.plist` is the real downloaded file for this bundle. Keep the same name
   and target membership ticked.
5. Open the downloaded plist, copy `REVERSED_CLIENT_ID`
   (starts `com.googleusercontent.apps.`), paste it into
   `DelhiNightsSwiftUI/Info.plist` replacing
   `com.googleusercontent.apps.679661724443-q77jlq5a15170uqa7r9dspn7ac7ioofg` (URL scheme for Google sign-in).
6. Firebase Console -> Authentication -> Sign-in method: confirm
   Google and Email/Password are enabled (already enabled for Flutter).
7. Run in Xcode (iPhone Simulator). First run downloads the Firebase +
   GoogleSignIn packages. Home should say "Live menu from Firestore",
   Profile should offer email + Google sign-in.
8. Test: sign in, add a dish, Pay at Counter -> check Admin Orders
   shows it; Reserve Table -> check Admin Reservations.

If the plist is still the placeholder, the app stays in labelled
sample mode and Profile shows the exact setup problem - it never
crashes on the placeholder.

Pending honestly: Apple sign-in (Apple Developer + Firebase Apple
provider), Stripe native/saved cards (test server only, no live
money), FCM push (APNs + Blaze), table locks/QR scanner, gift/referral
logic, special_deals live (rules publish), TestFlight.

Never put a Stripe secret key, service-account JSON or server secret in
this repo or the app.

## Logo / icon

Copy `assets/images/delhinightslogo.png` from the Flutter repo into an
asset catalog here and replace the splash coin + set AppIcon. Not copied
yet because this build was prepared without the binary asset.

## Structure

- `DelhiNightsSwiftUI/DelhiNightsApp.swift` - app + 6 tabs + floating bag bar
- `Views/` - Splash, Home/Menu, Cart/Checkout, Reserve/Offers/Orders, Voice/More
- `Models/Models.swift` - Branch, MenuItem, Cart, Order, sample data (labelled)
- `Services/AppStore.swift` - state, cart, promo, rewards, persistence
- `Services/FirebaseService.swift` - Firebase Auth/Firestore/Google sign-in
- `GoogleService-Info.plist` - real Firebase iOS config for com.delhinights.restaurantapp
- `Services/FirestoreREST.swift` - legacy REST reader (unused)
- `Services/FirebaseConfig.swift` - project constants, safe to commit
- `Theme/Theme.swift` - colours, 3D tilt, cards, tiny icons

## 1 Jan 2027 parity update

Header/bottom bar/segment/categories/Special Offers/Popular/Cart/Rewards-Gift-Promo/Secure Payment/success-review/Reorder/More now match the Flutter screenshots. Pickup total never adds delivery fee or tax (GST included). Sample menu/account/order history are labelled in the app until Firebase iOS config, sign-in, Firestore writes and Stripe native wiring are done.

## 2 Jan 2027 all-function build 6 (1.0.5)

Marker in branch bar: "All-function build 6".
- Cart footer, summary and payment all use ONE total:
  subtotal - promo - rewards - gift. Pickup FREE, GST included,
  NO Taxes & Fees line, no delivery fee. (Screenshot bug A$15.33
  total vs A$55.33 footer cannot recur: same store.total everywhere.)
- Live storeSettings/main: closed logic matches Flutter - holiday
  closed always blocks; inside opening hours the store is open even
  if Admin Store open is OFF (auto-open, no closed banner at opening
  time); outside hours closed with opens/closes time. Banner ticks.
- Pickup segment is a real page: pickup slots in opening hours,
  order items with steppers, Browse Menu, popular fill, checkout bar.
- Offers fills the page: offer grid, live promo_codes, special deals
  (live after special_deals rules publish, sample labelled until
  then), popular dishes. Deals add to cart.
- Reserve: live restaurantTables (sample 1-10 labelled until load),
  multi-table select with capacity check, booked tables disabled from
  tableLocks, Scan QR, pre-order items, special requests, opening
  hours + finish-before-close validation, locks + reservation write
  to Firestore for Admin.
- Promo: live promo_codes (percent/fixed/max/minimum/expiry), code
  entry in Cart. Gift cards: live balance for signed-in owner, claim
  by code. Rewards: live availablePoints, 200 pts = A$10 capped.
- Favourites sync to users/{uid}; live cart reprices and drops
  sold-out lines; Reorder shows status timeline; review submits to
  reviews collection; notifications/inbox read customer notifications.
- Voice: add with quantity, remove, reorder, checkout, reserve,
  offers, favourites, opening hours. Tap-a-phrase chips included.
- Facebook sign-in CODE is wired (OAuth -> Firebase credential).
  GATE (Ramesh, one time): create a Meta app, put its App ID in
  Info.plist FacebookAppID and fb<AppID> URL scheme (replace the
  REPLACE placeholders), enable Facebook in Firebase Console ->
  Authentication -> Sign-in method with that App ID + App Secret
  (secret only in Firebase Console, never in chat/repo). Until then
  tapping Facebook shows that exact setup message.
- QR camera: real camera on iPhone (permission prompt); Simulator
  has no camera, manual table entry is the test path there.
- Payment honest: Pay at Counter is live to Admin. Card is Stripe
  TEST only, labelled, no live money, native Stripe SDK pending.

## Profile build 10 (2 Jan 2027)
Profile hub + all profile pages: Rewards Wallet with barcode/history,
Promo Codes Available/Used, Refer a Friend, Gift Cards My/Buy (buy
gated on Stripe native test + server verification), Order History with
reservations, Track Order pickup timeline (no delivery), Notifications
with unread/mark-read, Settings with saved toggles, Favourites, logout.
Branch bar marker: "Profile build 10".

## 2 Jan 2027 Compile-fix build 11 update
Fixed MainActor compile error in ProfilePagesViews copyToPasteboard
(AppStore is @MainActor; helper now @MainActor). Audited all other
store mutations: they sit in SwiftUI View/button actions or
@MainActor classes (AppStore/FirebaseService/VoiceAssistant), and
Firebase/voice callbacks hop to @MainActor. Marker
"Compile-fix build 11", v1.0.10 (11).

## Stripe build 12 (real Stripe, test mode)
- Stripe iOS SDK (StripePaymentSheet via stripe-ios-spm) against the
  existing delhinights-payments server, Delhi tenant, TEST mode only.
  Publishable key comes from GET /delhi/config and is rejected unless
  pk_test_. No secret or live key in the app or repo.
- Checkout card, Reserve Pay Now and Buy Gift Card open the real
  Stripe PaymentSheet. Signed-in customers get customer + ephemeral
  key, so saved cards show in the sheet and a new card can be saved.
  More > Payment Details lists saved cards, add (SetupIntent),
  set default and delete via the server.
- After PaymentSheet completes, the app asks the server
  GET /delhi/payment-intent/:id and only writes the order /
  reservation / gift card as paid when the server confirms succeeded,
  exact amount, AUD and reference. Cancel/fail keeps the cart.
  If the Firestore write fails after verified payment, a retry
  button resends without paying again.
- Test card: 4000 0003 6000 0006 (AU), any future expiry and CVC.
  Decline test: 4000 0000 0000 0002.

## Saved-card build 13
- Checkout shows saved cards as selectable rows (brand, last4,
  expiry, Default badge; default preselected) plus a Use a new card
  row. Selected saved card is confirmed directly (3D Secure if the
  bank asks); new card opens Stripe PaymentSheet and can be saved.
  Both paths are verified on the payment server before the order is
  written as paid. Still Stripe TEST mode only.
- ACCOUNT NAME GATE: Ramesh's Stripe screenshot shows the account
  name "SRM Balloons" with a live-looking balance, not Delhi Nights.
  The payment server test keys belong to that Stripe account, so
  test payments appear there. Do NOT switch to live keys until
  Ramesh explicitly confirms which Stripe account Delhi Nights
  should use, the correct live publishable/secret keys and webhook
  are set in Vercel for the Delhi tenant, and the account display
  name is checked. The app rejects non-test keys until then.
