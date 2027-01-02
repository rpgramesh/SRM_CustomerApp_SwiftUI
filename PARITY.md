# Flutter -> SwiftUI parity checklist

Updated 1 Jan 2027 from Ramesh Flutter screenshots. Audited from `rpgramesh/SRM_CustomerApp` main (v1.0.3+7):
35 screen files, 17 services, 7 models. Status is honest:
Done = in this build, Partial = UI/sample only, Pending = not started.

| Flutter feature | SwiftUI | Notes |
|---|---|---|
| Splash animation | Partial | 3D coin/particles; exact DN logo video asset not copied yet |
| Branch selector Cobblebank/Truganina/Hoppers, saved | Done | Same branch ids, persisted |
| Header logo/search/QR/cart/favourite/profile badges + branch bar | Done | Same layout as Flutter screenshots |
| Bottom bar Menu/Offers/Home/Voice/Reorder/More | Done | DN logo Home, gold mic Voice |
| Menu/Reserve/Pickup/Offers segment + category icon tiles | Done | All/Sweets/Tiffin Curries/Tiffin Packs/Jumbo/Bulk/Snacks |
| Home, categories, search | Done | Search in header filters menu |
| Menu 180 items, images, sold-out live | Done in code, test pending | Firestore menuItems live listener; real GoogleService-Info.plist installed; live test pending |
| Favourites | Done | Local; Firestore sync pending |
| Cart Your Cart + items/rewards/gift/promo cards | Done (sample account) | Pickup total = subtotal - promo - rewards - gift; pickup FREE, GST included, NO delivery fee/tax |
| Secure Payment + success/review | Done (trial) | Almost there, order lines, Stripe saved-card row sample, Pay now, stars/comment/Start New Order/Logout; real Stripe pending |
| Cart live sold-out/closed banner | Partial | Live store state pending |
| Promo codes | Partial | DEEPAVALI101/PONGAL101 Apply/Remove as screenshot; promo_codes Firestore pending |
| Rewards 1pt/A$1, 200=A$10, wallet | Partial | Live availablePoints read after sign-in; earn/redeem server idempotency + barcode pending |
| Checkout pickup slots in opening hours | Partial | Date/time picker; hours/slot rules pending |
| Pay at Counter | Done in code, test pending | Signed-in writes Firestore orders (Flutter fields) for Admin; sample local order until sign-in |
| Stripe card, saved cards | Pending | Needs Stripe iOS SDK + existing test server; no live money |
| Reorder tab editable quantities + Total + Reorder | Done in code, test pending | Live orders listener customerId==uid after sign-in; sample history until then |
| Reserve table, tables, locks, QR, pre-order | Partial | Signed-in writes Firestore reservations (Flutter fields); tables/locks/QR/hours pending |
| Offers / Special Deals Party/Bulk/Takeaway | Partial | Sample cards; needs special_deals rules publish first |
| Voice assistant rule-based | Partial | Real speech, add item + reorder; booking/pickup-time intents pending |
| Google / email sign-in | Done in code, test pending | Firebase Auth + GoogleSignIn SPM; real plist + REVERSED_CLIENT_ID URL scheme installed; sign-in test pending. Apple sign-in pending (Developer + provider) |
| Profile / personal details | Done in code, test pending | users/{uid} name/mobile/email + user_loyalty_data points after sign-in |
| Gift cards, referral | Partial | Rows only; buy/claim/referral logic pending, gift stays Stripe test until server verifies |
| Reviews (Google 4.2/582) | Partial | Row only; server google-reviews call pending |
| Notifications / FCM push | Pending | Needs Firebase Messaging SPM + APNs + Blaze for closed-app push |
| Biometric unlock | Pending | LocalAuthentication, after sign-in exists |
| Table QR scanner | Pending | AVFoundation scanner |
| Crashlytics / Performance | Pending | Firebase SPM |
| Delivery | Disabled | Same decision as Flutter, do not enable |

## Next phases in order

1. Ramesh runs this build on iPhone, recording verdict on look/animation.
2. Done: iOS app com.delhinights.restaurantapp registered in delhinightsapps; real GoogleService-Info.plist + URL scheme installed
   (README steps), then live menu/sign-in/orders test vs Admin.
3. Apple sign-in, FCM.
4. Stripe iOS SDK against the existing test server, saved cards.
5. Reserve tables/locks/QR, opening-hours slots, special deals live.
6. App icon/logo asset, TestFlight (needs Apple Developer enrolment).

## 2 Jan 2027 build 6 update
Done in code, test pending: one-total cart (no tax/fees), live
storeSettings closed/auto-open logic, Pickup page with slots, Offers
fill + live promos/deals, Reserve live tables/locks/capacity/QR/
pre-order, gift claim + live balance, favourites sync, voice intents,
notifications, review submit, Facebook OAuth code (Meta/Firebase
gate), QR camera (real iPhone; Simulator manual entry).
Still pending: Stripe native test/saved cards, Apple sign-in, FCM,
special_deals rules publish, Facebook Meta app gate, TestFlight.

## 2 Jan 2027 Profile build 10 update
Profile hub grids (My Profile / Order History / Track Order /
Notifications / Settings / Favorites + Loyalty / Promo / Refer / Gift /
Order history / Track) with live pages: Rewards Wallet (member code,
barcode, redemption code, loyalty_points history), Promo Codes
Available/Used (promo_codes + user_promo_usage/paid orders, copy/apply),
Refer a Friend (referral_codes publish + referrals apply/history),
Gift Cards My/Buy tabs (live gift_cards, add-by-code; buying gated on
Stripe native test + server verification, no fake card), Order History
(orders customerId+userId, reservations), Track Order pickup timeline
(Placed/Confirmed/Preparing/Ready for pickup/Picked up, no delivery),
Notifications (live, unread, mark read, settings filter), Settings
(users.settings toggles, privacy/terms, password reset, sign out),
Favourites. Marker "Profile build 10", v1.0.9 (10).
Still pending: Stripe native/saved cards + gift-card buy, Apple sign-in,
Facebook Meta gate, FCM/APNs, special_deals rules publish, TestFlight.

Build 11: MainActor compile fix (copyToPasteboard @MainActor),
marker "Compile-fix build 11", v1.0.10 (11). Compile pending Xcode.

## Stripe build 12 update
Stripe card + saved cards: implemented (PaymentSheet, server-verified
before paid write, test mode only). Gift-card buy: implemented the
same way, card created only after server verification. Reserve
Pay Now: same verified flow. Compile + live test payment pending
Ramesh Xcode run.
