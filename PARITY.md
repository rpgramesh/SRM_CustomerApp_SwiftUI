# Flutter -> SwiftUI parity checklist

Audited from `rpgramesh/SRM_CustomerApp` main (v1.0.3+7):
35 screen files, 17 services, 7 models. Status is honest:
Done = in this build, Partial = UI/sample only, Pending = not started.

| Flutter feature | SwiftUI | Notes |
|---|---|---|
| Splash animation | Partial | 3D coin/particles; exact DN logo video asset not copied yet |
| Branch selector Cobblebank/Truganina/Hoppers, saved | Done | Same branch ids, persisted |
| Home, categories, search | Done | Category chips from menu data |
| Menu 180 items, images, sold-out live | Partial | Sample 8 labelled; live menuItems via REST once config added; images/emoji only |
| Favourites | Done | Local; Firestore sync pending |
| Cart, steppers, live sold-out/closed banner | Partial | Cart done + persisted; live store state pending |
| Promo codes | Partial | Sample WELCOME10 check; promo_codes Firestore pending |
| Rewards 1pt/A$1, 200=A$10, wallet | Partial | Points local; loyalty Firestore + barcode pending |
| Checkout pickup slots in opening hours | Partial | Date/time picker; hours/slot rules pending |
| Pay at Counter | Done | Local order creation |
| Stripe card, saved cards | Pending | Needs Stripe iOS SDK + existing test server; no live money |
| Order history, tracking timeline, reorder | Partial | Local orders; Firestore orders stream pending (Admin paid-only rule must be kept) |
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
