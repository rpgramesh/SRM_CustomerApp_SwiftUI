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
| Menu 180 items, images, sold-out live | Partial | Sample items/prices matching screenshots, labelled; real delhinights.au photos where known, DN logo fallback; live menuItems via REST once config added |
| Favourites | Done | Local; Firestore sync pending |
| Cart Your Cart + items/rewards/gift/promo cards | Done (sample account) | Pickup total = subtotal - promo - rewards - gift; pickup FREE, GST included, NO delivery fee/tax |
| Secure Payment + success/review | Done (trial) | Almost there, order lines, Stripe saved-card row sample, Pay now, stars/comment/Start New Order/Logout; real Stripe pending |
| Cart live sold-out/closed banner | Partial | Live store state pending |
| Promo codes | Partial | DEEPAVALI101/PONGAL101 Apply/Remove as screenshot; promo_codes Firestore pending |
| Rewards 1pt/A$1, 200=A$10, wallet | Partial | Points local; loyalty Firestore + barcode pending |
| Checkout pickup slots in opening hours | Partial | Date/time picker; hours/slot rules pending |
| Pay at Counter | Done | Local order creation |
| Stripe card, saved cards | Pending | Needs Stripe iOS SDK + existing test server; no live money |
| Reorder tab editable quantities + Total + Reorder | Done (sample history) | Firestore orders stream pending (Admin paid-only rule must be kept) |
| Reserve table, tables, locks, QR, pre-order | Partial | Details form only; tables/locks/QR/hours pending |
| Offers / Special Deals Party/Bulk/Takeaway | Partial | Sample cards; needs special_deals rules publish first |
| Voice assistant rule-based | Partial | Real speech, add item + reorder; booking/pickup-time intents pending |
| Google / Apple / email sign-in | Pending | Needs Firebase Auth SPM + providers; Apple provider not enabled yet |
| Profile / personal details | Partial | Local save; Firestore customers pending |
| Gift cards, referral | Partial | Rows only; buy/claim/referral logic pending, gift stays Stripe test until server verifies |
| Reviews (Google 4.2/582) | Partial | Row only; server google-reviews call pending |
| Notifications / FCM push | Pending | Needs Firebase Messaging SPM + APNs + Blaze for closed-app push |
| Biometric unlock | Pending | LocalAuthentication, after sign-in exists |
| Table QR scanner | Pending | AVFoundation scanner |
| Crashlytics / Performance | Pending | Firebase SPM |
| Delivery | Disabled | Same decision as Flutter, do not enable |

## Next phases in order

1. Ramesh runs this build on iPhone, recording verdict on look/animation.
2. Firebase iOS app registration + config -> live menu.
3. Firebase SPM: Auth (Google/Apple/email), Firestore orders/reservations
   writes with the same document fields Admin reads, FCM.
4. Stripe iOS SDK against the existing test server, saved cards.
5. Reserve tables/locks/QR, opening-hours slots, special deals live.
6. App icon/logo asset, TestFlight (needs Apple Developer enrolment).
