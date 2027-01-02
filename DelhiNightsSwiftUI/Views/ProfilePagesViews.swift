import SwiftUI
import UIKit

/// All Profile-related pages, parity with the Flutter profile screens:
/// hub grids, Rewards Wallet, Promo Codes, Refer a Friend, Gift Cards,
/// Order History (+ reservations), Track Order, Notifications, Settings.
/// Live Firestore where the Flutter collections exist; honest gates for
/// Stripe test gift-card buying is live via the payment server;
/// Facebook/Apple sign-in remain honest gates.

struct ProfileHubGrid: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        VStack(spacing: 13) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 11) {
                hubLink("My Profile", "person.fill") { MyProfilePage() }
                hubLink("Order History", "clock.arrow.circlepath") { OrderHistoryPage() }
                hubLink("Track Order", "location.circle.fill") { TrackOrderPage() }
                hubLink("Notifications", "bell.fill", badge: store.unreadNotifications) { NotificationsPage() }
                hubLink("Settings", "gearshape.fill") { SettingsPage() }
                hubLink("Favorites", "heart.fill") { FavouritesView() }
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 11) {
                hubLink("Loyalty points", "star.circle.fill", detail: "Rewards") { RewardsWalletPage() }
                hubLink("Promo codes", "tag.fill", detail: "Offers") { PromoCodesPage() }
                hubLink("Refer a friend", "person.badge.plus", detail: "Earn 200 pts") { ReferFriendPage() }
                hubLink("Gift Cards", "gift.fill", detail: "Balance \(aud(store.giftCardBalance))") { GiftCardsPage() }
                hubLink("Order history", "doc.text.fill", detail: "Past orders") { OrderHistoryPage() }
                hubLink("Track order", "shippingbox.fill", detail: "Live status") { TrackOrderPage() }
            }
        }
    }
    private func hubLink<Destination: View>(_ title: String, _ system: String,
                                            detail: String? = nil, badge: Int = 0,
                                            @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink(destination: destination()) {
            VStack(spacing: 7) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: system).font(.title3).foregroundStyle(DN.green)
                        .frame(width: 46, height: 46)
                        .background(DN.gold.opacity(0.16), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    if badge > 0 {
                        Text("\(badge)").font(.system(size: 10, weight: .black)).foregroundStyle(.white)
                            .padding(.horizontal, 5).padding(.vertical, 1)
                            .background(.red, in: Capsule()).offset(x: 7, y: -6)
                    }
                }
                Text(title).font(.caption.bold()).foregroundStyle(DN.ink)
                    .multilineTextAlignment(.center).lineLimit(2)
                if let detail {
                    Text(detail).font(.caption2).foregroundStyle(DN.muted).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity).padding(.vertical, 15).padding(.horizontal, 6)
            .dnCard()
        }
        .buttonStyle(.plain)
    }
}

private struct PageScroll<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 14) { content() }
                .padding(16).padding(.bottom, 28)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.visible)
        .scrollBounceBehavior(.always)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DN.cream)
    }
}

private struct SignInGate: View {
    @EnvironmentObject var store: AppStore
    let text: String
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "person.crop.circle.badge.exclamationmark")
                .font(.system(size: 46)).foregroundStyle(DN.gold)
            Text(text).font(.subheadline).foregroundStyle(DN.muted)
                .multilineTextAlignment(.center)
            GoldButton(title: "Sign in", system: "person.fill") { store.showProfile = true }
        }
        .frame(maxWidth: .infinity).padding(.vertical, 44)
    }
}

@MainActor
private func copyToPasteboard(_ text: String, store: AppStore, message: String) {
    UIPasteboard.general.string = text
    store.lastMessage = message
}

// MARK: - My Profile (details)
struct MyProfilePage: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        PageScroll {
            if store.isSignedIn {
                VStack(alignment: .leading, spacing: 13) {
                    Label("My details", systemImage: "person.text.rectangle.fill")
                        .font(.headline).foregroundStyle(DN.green)
                    Text(store.signedInEmail ?? "").font(.subheadline.bold()).foregroundStyle(DN.ink)
                    TextField("Your name", text: $store.customerName)
                        .padding(13).background(DN.cream, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(DN.border))
                    TextField("Mobile 04xx xxx xxx", text: $store.customerMobile)
                        .keyboardType(.phonePad)
                        .padding(13).background(DN.cream, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(DN.border))
                    Label("Pickup branch: Delhi Nights - \(store.branch.name)", systemImage: "mappin.circle.fill")
                        .font(.caption.bold()).foregroundStyle(DN.green)
                    GoldButton(title: "Save details", system: "checkmark.circle.fill") {
                        store.saveProfile()
                        store.lastMessage = "Details saved"
                    }
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading).dnCard()
                ProfileHubGrid()
            } else {
                SignInGate(text: "Sign in to see and edit your profile details.")
            }
        }
        .navigationTitle("My Profile")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Rewards Wallet
struct RewardsWalletPage: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        PageScroll {
            if store.isSignedIn {
                walletCard
                Label("Earn 1 point per A$1 food subtotal. 200 points = A$10 member money at checkout.",
                      systemImage: "info.circle.fill")
                    .font(.caption).foregroundStyle(DN.ink)
                    .padding(13).frame(maxWidth: .infinity, alignment: .leading).dnCard()
                Text("Points history").font(.headline).foregroundStyle(DN.ink)
                if store.loyaltyHistory.isEmpty {
                    Text("No points yet. Place an order to start earning.")
                        .font(.subheadline).foregroundStyle(DN.muted)
                        .frame(maxWidth: .infinity).padding(.vertical, 26).dnCard()
                } else {
                    ForEach(store.loyaltyHistory) { entry in
                        HStack(spacing: 12) {
                            Image(systemName: entry.points >= 0 ? "plus.circle.fill" : "gift.fill")
                                .font(.title3).foregroundStyle(entry.points >= 0 ? .green : DN.gold)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.description).font(.subheadline.bold()).foregroundStyle(DN.ink)
                                Text(entry.createdAt.formatted(date: .numeric, time: .omitted))
                                    .font(.caption).foregroundStyle(DN.muted)
                            }
                            Spacer()
                            Text(entry.points >= 0 ? "+\(entry.points)" : "\(entry.points)")
                                .font(.subheadline.bold())
                                .foregroundStyle(entry.points >= 0 ? .green : .red)
                        }
                        .padding(14).dnCard()
                    }
                }
            } else {
                SignInGate(text: "Sign in to see your Rewards Wallet, points and member money.")
            }
        }
        .navigationTitle("Rewards Wallet")
        .navigationBarTitleDisplayMode(.inline)
    }
    private var walletCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.customerName.isEmpty ? (store.signedInName.isEmpty ? "Delhi Nights member" : store.signedInName) : store.customerName)
                        .font(.headline).foregroundStyle(.white)
                    Text(store.memberId).font(.caption).foregroundStyle(.white.opacity(0.75))
                }
                Spacer()
                Image(systemName: "star.circle.fill").font(.title2).foregroundStyle(.white)
            }
            HStack(alignment: .firstTextBaseline) {
                Text("\(store.rewardPoints)").font(.system(size: 44, weight: .black)).foregroundStyle(.white)
                Text("Points").foregroundStyle(.white.opacity(0.85))
                Spacer()
                Text(aud(store.memberMoney)).font(.system(size: 34, weight: .black)).foregroundStyle(.white)
            }
            ProgressView(value: Double(store.rewardPoints % 200), total: 200).tint(.white)
            Text(store.memberMoney > 0
                 ? "You have \(aud(store.memberMoney)) member money. Use it at checkout."
                 : "\(200 - (store.rewardPoints % 200)) more points for A$10 member money.")
                .font(.caption.bold()).foregroundStyle(.white)
            VStack(spacing: 7) {
                BarcodeView(code: store.memberId)
                HStack(spacing: 8) {
                    Text(store.memberId).font(.subheadline.bold()).tracking(1.2).foregroundStyle(DN.ink)
                    Button {
                        copyToPasteboard(store.memberId, store: store, message: "Member code copied")
                    } label: { Image(systemName: "doc.on.doc") }
                }
                Text("Redemption code \(store.redemptionCode) - worth \(aud(store.memberMoney))")
                    .font(.caption.bold()).foregroundStyle(DN.green)
            }
            .padding(14).frame(maxWidth: .infinity)
            .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [DN.deepGreen, DN.green, Color(red: 0.25, green: 0.55, blue: 0.36)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: DN.green.opacity(0.3), radius: 14, y: 8)
    }
}

/// Deterministic barcode bars from the member code, same idea as Flutter.
struct BarcodeView: View {
    let code: String
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<(code.count * 4), id: \.self) { i in
                let scalars = Array(code.unicodeScalars)
                let width = CGFloat((Int(scalars[i % scalars.count].value) + i) % 3 + 1)
                Rectangle().fill(Color.black).frame(width: width, height: 58)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Promo Codes
struct PromoCodesPage: View {
    @EnvironmentObject var store: AppStore
    @State private var tab = 0
    @State private var codeText = ""
    var body: some View {
        PageScroll {
            Picker("Promo", selection: $tab) {
                Text("Available").tag(0)
                Text("Used").tag(1)
            }
            .pickerStyle(.segmented)
            if tab == 0 {
                VStack(alignment: .leading, spacing: 11) {
                    Text("Have a promo code?").font(.headline).foregroundStyle(DN.ink)
                    HStack(spacing: 10) {
                        TextField("Enter promo code", text: $codeText)
                            .textInputAutocapitalization(.characters).autocorrectionDisabled()
                            .padding(13).background(.white, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(DN.border))
                        Button("Apply") {
                            store.applyPromoCode(codeText)
                            if store.appliedPromo != nil && store.cartCount > 0 { store.showCart = true }
                        }
                        .font(.subheadline.bold()).foregroundStyle(.white)
                        .padding(.horizontal, 20).padding(.vertical, 14)
                        .background(DN.orange, in: RoundedRectangle(cornerRadius: 12))
                    }
                    if store.usingSamplePromos {
                        Text("Sample promo codes until live promo_codes load.")
                            .font(.caption2).foregroundStyle(DN.muted)
                    }
                }
                .padding(16).dnCard()
                ForEach(store.promos) { promo in
                    promoCard(promo)
                }
            } else if store.usedPromos.isEmpty {
                Text(store.isSignedIn ? "No used promo codes yet." : "Sign in to see your used promo codes.")
                    .font(.subheadline).foregroundStyle(DN.muted)
                    .frame(maxWidth: .infinity).padding(.vertical, 34).dnCard()
            } else {
                ForEach(store.usedPromos) { usage in
                    HStack(spacing: 12) {
                        TinyIcon(system: "tag.fill", tint: .orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(usage.code).font(.subheadline.bold()).foregroundStyle(DN.ink)
                            Text(usage.usedAt.map { "Used \($0.formatted(date: .numeric, time: .omitted))" } ?? "Used")
                                .font(.caption).foregroundStyle(DN.muted)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            if usage.discountAmount > 0 {
                                Text("-" + aud(usage.discountAmount)).font(.subheadline.bold()).foregroundStyle(.green)
                            }
                            if usage.orderAmount > 0 {
                                Text("Order \(aud(usage.orderAmount))").font(.caption).foregroundStyle(DN.muted)
                            }
                        }
                    }
                    .padding(14).dnCard()
                }
            }
        }
        .navigationTitle("Promo Codes")
        .navigationBarTitleDisplayMode(.inline)
    }
    private func promoCard(_ promo: Promo) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 11) {
                TinyIcon(system: "tag.fill", tint: .orange)
                VStack(alignment: .leading, spacing: 3) {
                    Text(promo.title).font(.headline).foregroundStyle(DN.ink)
                    Text(promo.percentOff > 0 ? "\(Int(promo.percentOff))%" : aud(promo.fixedOff))
                        .font(.caption.bold()).foregroundStyle(DN.orange)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(DN.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 7))
                }
                Spacer()
                if store.appliedPromo?.id == promo.id {
                    Text("Applied").font(.caption.bold()).foregroundStyle(.green)
                }
            }
            Text(promo.note).font(.caption).foregroundStyle(DN.muted)
            Text("Min Order: \(aud(promo.minimum))").font(.caption).foregroundStyle(DN.muted)
            if let until = promo.validUntil {
                Text("Valid until: \(until.formatted(date: .numeric, time: .omitted))")
                    .font(.caption).foregroundStyle(DN.muted)
            }
            HStack(spacing: 10) {
                Spacer()
                Button("Copy Code") {
                    copyToPasteboard(promo.id, store: store, message: "\(promo.id) copied")
                }
                .font(.caption.bold()).foregroundStyle(.white)
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(DN.orange, in: RoundedRectangle(cornerRadius: 10))
                Button(store.appliedPromo?.id == promo.id ? "Remove" : "Apply") {
                    if store.appliedPromo?.id == promo.id {
                        store.removePromo()
                    } else {
                        store.applyPromo(promo)
                        if store.appliedPromo != nil && store.cartCount > 0 { store.showCart = true }
                        if store.cartCount == 0 && store.appliedPromo == nil {
                            store.lastMessage = "Add dishes first, then apply \(promo.id) in Cart. Code copied for you."
                            UIPasteboard.general.string = promo.id
                        }
                    }
                }
                .font(.caption.bold()).foregroundStyle(.white)
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(DN.green, in: RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(DN.orange.opacity(0.75), lineWidth: 1.4))
    }
}

// MARK: - Refer a Friend
struct ReferFriendPage: View {
    @EnvironmentObject var store: AppStore
    @State private var codeText = ""
    var body: some View {
        PageScroll {
            if store.isSignedIn {
                VStack(spacing: 10) {
                    Image(systemName: "gift.fill").font(.system(size: 42)).foregroundStyle(.white)
                    Text("Share & Earn").font(.title2.bold()).foregroundStyle(.white)
                    Text("Friend gets 100 points. You get 200 points (A$10 member money) after their first paid order.")
                        .font(.caption).foregroundStyle(.white.opacity(0.92))
                        .multilineTextAlignment(.center)
                    Text("Your Referral Code").font(.caption).foregroundStyle(.white.opacity(0.8))
                    HStack(spacing: 10) {
                        Text(store.memberId).font(.title3.bold()).tracking(1.4).foregroundStyle(.white)
                        Button {
                            copyToPasteboard(store.memberId, store: store, message: "Referral code copied")
                        } label: { Image(systemName: "doc.on.doc").foregroundStyle(.white) }
                        ShareLink(item: "Join Delhi Nights and use my referral code \(store.memberId). You get 100 points after your first paid order.") {
                            Image(systemName: "square.and.arrow.up").foregroundStyle(.white)
                        }
                    }
                }
                .padding(20).frame(maxWidth: .infinity)
                .background(LinearGradient(colors: [DN.orange, Color(red: 0.85, green: 0.42, blue: 0.10)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                HStack(spacing: 11) {
                    stat("\(store.referrals.count)", "Total Referrals")
                    stat("\(store.referrals.filter { $0.status != "completed" }.count)", "Pending")
                    stat("\(store.referrals.filter { $0.status == "completed" }.count * 200)", "Points Earned")
                }
                VStack(alignment: .leading, spacing: 11) {
                    Text("Have a referral code?").font(.headline).foregroundStyle(DN.ink)
                    HStack(spacing: 10) {
                        TextField("Enter referral code", text: $codeText)
                            .textInputAutocapitalization(.characters).autocorrectionDisabled()
                            .padding(13).background(.white, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(DN.border))
                        Button("Apply") { Task { await store.applyReferralCode(codeText) } }
                            .font(.subheadline.bold()).foregroundStyle(DN.green)
                            .padding(.horizontal, 20).padding(.vertical, 14)
                            .background(DN.gold.opacity(0.22), in: Capsule())
                    }
                }
                Text("Referral History").font(.headline).foregroundStyle(DN.ink)
                if store.referrals.isEmpty {
                    Text("No referrals yet. Share your code with a friend.")
                        .font(.subheadline).foregroundStyle(DN.muted)
                        .frame(maxWidth: .infinity).padding(.vertical, 26).dnCard()
                } else {
                    ForEach(store.referrals) { referral in
                        HStack(spacing: 12) {
                            Image(systemName: referral.status == "completed" ? "checkmark.circle.fill" : "hourglass")
                                .foregroundStyle(referral.status == "completed" ? .green : DN.orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(referral.friendName).font(.subheadline.bold()).foregroundStyle(DN.ink)
                                Text(referral.status == "completed" ? "Completed" : "Pending first order")
                                    .font(.caption).foregroundStyle(DN.muted)
                            }
                            Spacer()
                            Text("200 pts").font(.caption.bold()).foregroundStyle(DN.muted)
                        }
                        .padding(14).dnCard()
                    }
                }
            } else {
                SignInGate(text: "Sign in to get your referral code and earn points.")
            }
        }
        .navigationTitle("Refer a Friend")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if store.isSignedIn { store.ensureReferralCode() } }
    }
    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            Text(value).font(.title3.bold()).foregroundStyle(DN.ink)
            Text(label).font(.caption2).foregroundStyle(DN.muted).lineLimit(1)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 15).dnCard()
    }
}

// MARK: - Gift Cards
struct GiftCardsPage: View {
    @EnvironmentObject var store: AppStore
    @State private var tab = 0
    @State private var codeText = ""
    @State private var buyAmount = 50.0
    @StateObject private var checkout = StripeCheckout()
    @State private var buyNote = ""
    @State private var pendingGift: (code: String, amount: Double, intentId: String)? = nil
    var body: some View {
        PageScroll {
            Picker("Gift cards", selection: $tab) {
                Text("My Gift Cards").tag(0)
                Text("Buy Gift Card").tag(1)
            }
            .pickerStyle(.segmented)
            if !store.isSignedIn {
                SignInGate(text: "Sign in to see, add and buy gift cards.")
            } else if tab == 0 {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Total Gift Card Balance").font(.caption.bold()).foregroundStyle(.white.opacity(0.9))
                    Text(aud(store.giftCardBalance)).font(.system(size: 36, weight: .black)).foregroundStyle(.white)
                    Text("\(store.giftCards.count) gift cards").font(.caption).foregroundStyle(.white.opacity(0.9))
                }
                .padding(18).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(red: 0.28, green: 0.55, blue: 0.28),
                            in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                HStack(spacing: 10) {
                    TextField("Add gift card code", text: $codeText)
                        .textInputAutocapitalization(.characters).autocorrectionDisabled()
                        .padding(13).background(.white, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(DN.border))
                    Button("Add") {
                        Task {
                            await store.claimGiftCard(code: codeText)
                            codeText = ""
                        }
                    }
                    .font(.subheadline.bold()).foregroundStyle(DN.green)
                    .padding(.horizontal, 22).padding(.vertical, 14)
                    .background(DN.gold.opacity(0.22), in: Capsule())
                }
                if store.giftCards.isEmpty {
                    Text("No gift cards yet. Add a code above or buy one.")
                        .font(.subheadline).foregroundStyle(DN.muted)
                        .frame(maxWidth: .infinity).padding(.vertical, 30).dnCard()
                } else {
                    ForEach(store.giftCards) { card in
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                Text(card.title).font(.headline).foregroundStyle(DN.ink)
                                Spacer()
                                Text(card.isUsed ? "Used" : "Active")
                                    .font(.caption.bold())
                                    .foregroundStyle(card.isUsed ? DN.muted : .green)
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .overlay(Capsule().stroke(DN.border))
                            }
                            Text(aud(card.balance)).font(.title3.bold()).foregroundStyle(.green)
                            if let expiry = card.expiresAt {
                                Text("Expires \(expiry.formatted(date: .numeric, time: .omitted))")
                                    .font(.caption).foregroundStyle(DN.muted)
                            }
                            HStack {
                                Text(card.code).font(.subheadline).foregroundStyle(DN.ink)
                                Spacer()
                                Button {
                                    copyToPasteboard(card.code, store: store, message: "Gift card code copied")
                                } label: { Image(systemName: "doc.on.doc").foregroundStyle(DN.muted) }
                            }
                        }
                        .padding(16).frame(maxWidth: .infinity, alignment: .leading).dnCard()
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Buy a gift card").font(.title3.bold()).foregroundStyle(DN.ink)
                    Text("Choose amount. Real Stripe test payment: the server verifies the payment first, then the gift card is created. Test card 4000 0003 6000 0006, no live money.")
                        .font(.caption).foregroundStyle(DN.muted)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach([25.0, 50.0, 75.0, 100.0], id: \.self) { amount in
                            Button("A$\(Int(amount))") { buyAmount = amount }
                                .font(.subheadline.bold())
                                .foregroundStyle(buyAmount == amount ? .white : DN.green)
                                .frame(maxWidth: .infinity).padding(.vertical, 13)
                                .background(buyAmount == amount ? DN.green : .white, in: Capsule())
                                .overlay(Capsule().stroke(DN.border))
                        }
                    }
                    if !buyNote.isEmpty {
                        Text(buyNote).font(.caption.bold()).foregroundStyle(.red)
                    }
                    if pendingGift != nil {
                        Button("Retry saving paid gift card (do not pay again)") {
                            Task { await savePendingGift() }
                        }
                        .font(.subheadline.bold()).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                        .background(DN.green, in: Capsule())
                    }
                    GoldButton(title: checkout.busy ? "Opening Stripe..." : "Buy \(aud(buyAmount)) gift card (Stripe test)",
                               system: "gift.fill") {
                        Task { await buyGift() }
                    }
                    Text("Already have a code? Use My Gift Cards > Add gift card code.")
                        .font(.caption).foregroundStyle(DN.muted)
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading).dnCard()
            }
        }
        .stripeSheet(checkout)
        .navigationTitle("Gift Cards")
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension GiftCardsPage {
    private func buyGift() async {
        buyNote = ""
        let cents = Int((buyAmount * 100).rounded())
        let code = "DN" + String(FirestoreDocId.make().prefix(8)).uppercased()
        let amount = buyAmount
        checkout.onMessage = { buyNote = $0 }
        checkout.onCompleted = { data in
            Task {
                do {
                    try await StripeService.shared.verifyPaid(data)
                    pendingGift = (code: code, amount: amount,
                                   intentId: data.paymentIntentId)
                    await savePendingGift()
                } catch {
                    buyNote = error.localizedDescription
                }
            }
        }
        await checkout.pay(amountCents: cents, giftCardCode: code,
                           branchId: store.branch.id,
                           email: store.signedInEmail ?? "",
                           name: store.customerName.isEmpty ? store.signedInName : store.customerName)
    }

    private func savePendingGift() async {
        guard let pendingGift else { return }
        let ok = await store.buyGiftCard(amount: pendingGift.amount,
                                         code: pendingGift.code,
                                         stripePaymentIntentId: pendingGift.intentId)
        if ok {
            self.pendingGift = nil
            tab = 0
        } else {
            buyNote = "Payment verified, but saving the gift card failed. Tap Retry saving - do not pay again."
        }
    }
}

// MARK: - Order History + reservations
struct OrderHistoryPage: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        PageScroll {
            if !store.isSignedIn {
                Label("Sample order history until sign-in. Sign in for your live orders and reservations.",
                      systemImage: "info.circle.fill")
                    .font(.caption).foregroundStyle(DN.muted)
            }
            if store.orders.isEmpty && store.reservations.isEmpty {
                Text("No orders yet. Your pickup orders and table reservations will show here.")
                    .font(.subheadline).foregroundStyle(DN.muted)
                    .frame(maxWidth: .infinity).padding(.vertical, 40).dnCard()
            }
            ForEach(store.orders) { order in
                orderCard(order)
            }
            ForEach(store.reservations) { reservation in
                reservationCard(reservation)
            }
        }
        .navigationTitle("My Orders")
        .navigationBarTitleDisplayMode(.inline)
    }
    private func orderCard(_ order: Order) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Order #\(order.id)").font(.headline).foregroundStyle(DN.ink).lineLimit(1)
                Spacer()
                Text(paidLabel(order)).font(.caption.bold()).foregroundStyle(.green)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Color.green.opacity(0.14), in: Capsule())
            }
            Text("Ordered \(order.createdAt.formatted(date: .numeric, time: .shortened)) · \(order.status.label)")
                .font(.caption).foregroundStyle(DN.muted)
            Divider()
            ForEach(Array(order.items.enumerated()), id: \.offset) { _, line in
                HStack {
                    Text("\(line.quantity) × \(line.name)").font(.subheadline).foregroundStyle(DN.ink)
                    Spacer()
                    Text("AUD \(String(format: "%.2f", line.price * Double(line.quantity)))")
                        .font(.caption).foregroundStyle(DN.muted)
                }
            }
            if order.discountAmount > 0.005 {
                HStack {
                    Text(order.promoCode.isEmpty ? "Discount" : "Discount (\(order.promoCode))")
                        .font(.caption).foregroundStyle(.green)
                    Spacer()
                    Text("-AUD \(String(format: "%.2f", order.discountAmount))")
                        .font(.caption.bold()).foregroundStyle(.green)
                }
            }
            Divider()
            HStack {
                Text(order.paymentStatus.lowercased() == "pay_at_counter" ? "Pay at counter" : "Payment successful")
                    .font(.caption.bold()).foregroundStyle(.green)
                Spacer()
                Text("AUD \(String(format: "%.2f", order.total))")
                    .font(.headline).foregroundStyle(DN.orange)
            }
            HStack(spacing: 10) {
                NavigationLink(destination: TrackOrderPage(order: order)) {
                    Label("Track", systemImage: "location.circle.fill")
                        .font(.caption.bold()).foregroundStyle(DN.green)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .overlay(Capsule().stroke(DN.green))
                }
                Button("Reorder") {
                    store.reorder(order)
                    if store.cartCount > 0 { store.showCart = true }
                }
                .font(.caption.bold()).foregroundStyle(.white)
                .padding(.horizontal, 18).padding(.vertical, 10)
                .background(DN.green, in: Capsule())
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).dnCard()
    }
    private func paidLabel(_ order: Order) -> String {
        switch order.paymentStatus.lowercased() {
        case "succeeded", "paid": return "Paid"
        case "pay_at_counter": return "Pay at Counter"
        default: return order.status.label
        }
    }
    private func reservationCard(_ reservation: ReservationRecord) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label("Table Reservation #\(reservation.id)", systemImage: "chair.fill")
                    .font(.headline).foregroundStyle(DN.ink).lineLimit(1)
                Spacer()
                Text(reservation.status.uppercased()).font(.caption.bold())
                    .foregroundStyle(reservation.status.lowercased() == "cancelled" ? DN.muted : .green)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Color.green.opacity(0.12), in: Capsule())
            }
            HStack(spacing: 14) {
                Label(reservation.tableNumbers.isEmpty ? "Table -" : reservation.tableNumbers.map { "Table \($0)" }.joined(separator: " + ") + " for \(reservation.partySize)",
                      systemImage: "chair.fill")
                if !reservation.dateText.isEmpty { Label(reservation.dateText, systemImage: "calendar") }
                if !reservation.timeText.isEmpty { Label(reservation.timeText, systemImage: "clock.fill") }
                Label("\(reservation.durationMinutes) min", systemImage: "timer")
            }
            .font(.caption.bold()).foregroundStyle(DN.ink)
            ForEach(Array(reservation.items.enumerated()), id: \.offset) { _, line in
                HStack(spacing: 10) {
                    ThumbImage(imageURL: line.imageURL, emoji: line.emoji, size: 36)
                    Text("\(line.quantity) × \(line.name)").font(.subheadline).foregroundStyle(DN.ink)
                    Spacer()
                    Text("AUD \(String(format: "%.2f", line.price * Double(line.quantity)))")
                        .font(.caption).foregroundStyle(DN.muted)
                }
            }
            HStack {
                Text(reservation.paymentStatus.lowercased() == "paid" ? "Paid" : "Pay at restaurant")
                    .font(.caption.bold()).foregroundStyle(.green)
                Spacer()
                Text("AUD \(String(format: "%.2f", reservation.total))")
                    .font(.headline).foregroundStyle(DN.orange)
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).dnCard()
    }
}

// MARK: - Track Order (pickup only, no delivery steps)
struct TrackOrderPage: View {
    @EnvironmentObject var store: AppStore
    var order: Order? = nil
    private var tracked: Order? { order ?? store.activeOrder ?? store.orders.first }
    var body: some View {
        PageScroll {
            if let tracked {
                VStack(alignment: .leading, spacing: 13) {
                    HStack {
                        Label("Order #\(tracked.id)", systemImage: "doc.text.fill")
                            .font(.headline).foregroundStyle(DN.ink).lineLimit(1)
                        Spacer()
                        Text("AUD \(String(format: "%.2f", tracked.total))")
                            .font(.headline).foregroundStyle(DN.orange)
                    }
                    Text("Placed \(tracked.createdAt.formatted(date: .numeric, time: .shortened)) · Pickup \(tracked.pickupTime.formatted(date: .omitted, time: .shortened))")
                        .font(.caption).foregroundStyle(DN.muted)
                    Text(tracked.items.map { "\($0.quantity) × \($0.name)" }.joined(separator: ", "))
                        .font(.subheadline).foregroundStyle(DN.ink)
                    Divider()
                    if tracked.status == .cancelled {
                        Label("This order was cancelled.", systemImage: "xmark.circle.fill")
                            .font(.headline).foregroundStyle(.red)
                    } else {
                        ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                            HStack(spacing: 12) {
                                Image(systemName: index <= tracked.status.step ? step.icon : "circle")
                                    .foregroundStyle(index <= tracked.status.step ? DN.orange : DN.border)
                                    .frame(width: 26)
                                Text(step.label)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(index <= tracked.status.step ? DN.ink : DN.muted)
                                Spacer()
                                if index == tracked.status.step {
                                    Text("CURRENT").font(.caption2.bold()).foregroundStyle(DN.orange)
                                }
                            }
                            .padding(.vertical, 5)
                        }
                    }
                    Text("Pickup only at Delhi Nights - \(store.branch.name). We will update the status here live.")
                        .font(.caption).foregroundStyle(DN.muted)
                    Button("Reorder this order") {
                        store.reorder(tracked)
                        if store.cartCount > 0 { store.showCart = true }
                    }
                    .font(.subheadline.bold()).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(DN.green, in: Capsule())
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading).dnCard()
            } else {
                VStack(spacing: 12) {
                    Text("🧾").font(.system(size: 52))
                    Text("No current order").font(.headline).foregroundStyle(DN.ink)
                    Text(store.isSignedIn
                         ? "Place a pickup order and track it here live."
                         : "Sign in and place a pickup order to track it here.")
                        .font(.subheadline).foregroundStyle(DN.muted).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 44).dnCard()
            }
        }
        .navigationTitle("Track Current Order")
        .navigationBarTitleDisplayMode(.inline)
    }
    private var steps: [(label: String, icon: String)] {
        [("Order placed", "doc.text.fill"),
         ("Confirmed", "checkmark.circle.fill"),
         ("Preparing", "fork.knife"),
         ("Ready for pickup", "takeoutbag.and.cup.and.straw.fill"),
         ("Picked up", "checkmark.seal.fill")]
    }
}

// MARK: - Notifications
struct NotificationsPage: View {
    @EnvironmentObject var store: AppStore
    private var visible: [AppNotification] {
        store.notifications.filter { item in
            switch item.type {
            case "promo": return store.settingsPrefs["promos"] == true
            case "order_status": return store.settingsPrefs["orderUpdates"] == true
            default: return true
            }
        }
    }
    var body: some View {
        PageScroll {
            if !store.isSignedIn {
                SignInGate(text: "Sign in to view notifications.")
            } else if visible.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "bell.slash.fill").font(.system(size: 44)).foregroundStyle(DN.gold)
                    Text("No notifications yet").font(.headline).foregroundStyle(DN.ink)
                    Text("Order, store and offer updates will appear here.")
                        .font(.subheadline).foregroundStyle(DN.muted).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 44).dnCard()
            } else {
                ForEach(visible) { item in
                    Button {
                        store.markNotificationRead(item)
                        if item.orderId != nil { store.tab = 4 }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: icon(item.type))
                                .foregroundStyle(item.isRead ? DN.muted : DN.green)
                                .frame(width: 38, height: 38)
                                .background(DN.gold.opacity(0.16), in: Circle())
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.title)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(DN.ink)
                                    .multilineTextAlignment(.leading)
                                if !item.body.isEmpty {
                                    Text(item.body).font(.caption).foregroundStyle(DN.muted)
                                        .multilineTextAlignment(.leading)
                                }
                                if let date = item.createdAt {
                                    Text(date.formatted(date: .numeric, time: .shortened))
                                        .font(.caption2).foregroundStyle(DN.muted)
                                }
                            }
                            Spacer()
                            if !item.isRead {
                                Circle().fill(.green).frame(width: 10, height: 10)
                            }
                        }
                        .padding(14).dnCard()
                    }
                    .buttonStyle(.plain)
                }
            }
            Text("Push notifications need Firebase Messaging + APNs setup. In-app notifications above are live.")
                .font(.caption2).foregroundStyle(DN.muted)
        }
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
    }
    private func icon(_ type: String) -> String {
        switch type {
        case "order_status": return "doc.text.fill"
        case "store": return "storefront.fill"
        case "promo": return "tag.fill"
        case "review_reply": return "star.fill"
        default: return "bell.fill"
        }
    }
}

// MARK: - Settings
struct SettingsPage: View {
    @EnvironmentObject var store: AppStore
    @State private var sheetText: (title: String, body: String)? = nil
    var body: some View {
        PageScroll {
            section("Notifications") {
                toggle("push", "Push Notifications", "Receive notifications on your device (APNs setup pending)")
                toggle("email", "Email Notifications", "Receive updates via email")
                toggle("orderUpdates", "Order Updates", "Get notified about order status")
                toggle("promos", "Promotional Offers", "Receive special deals and offers")
            }
            section("App Preferences") {
                row("Language", "App display language", "English")
                row("Currency", "Prices shown in", "AUD A$")
                row("Pickup branch", "Delhi Nights - \(store.branch.name)", store.branch.address)
            }
            section("Privacy & Security") {
                linkRow("lock.shield.fill", "Privacy Policy") {
                    sheetText = ("Privacy Policy",
                        "Delhi Nights collects your name, contact details and order history to prepare your pickup orders, run rewards, and send order updates. Card payments are processed by Stripe; card numbers are not stored in this app. Contact the restaurant to access or delete your personal information.")
                }
                linkRow("doc.text.fill", "Terms of Service") {
                    sheetText = ("Terms of Service",
                        "Orders are confirmed after payment or Pay at Counter. Preparation times are estimates and may change in busy periods. Promo codes, member money and gift cards cannot be exchanged for cash. Gift cards expire 12 months after issue unless stated otherwise.")
                }
            }
            section("Account") {
                if store.isSignedIn {
                    linkRow("key.fill", "Change Password") {
                        Task { await store.sendPasswordReset() }
                    }
                    row("Linked Accounts", store.signedInEmail ?? "", "Signed in")
                    Button(role: .destructive) { store.signOut() } label: {
                        Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                            .font(.subheadline.bold()).foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 6)
                    }
                } else {
                    Text("Sign in from Profile for password, linked accounts and saved settings.")
                        .font(.caption).foregroundStyle(DN.muted)
                }
            }
            section("About") {
                row("App Version", DN.buildMarker, "v1.0.10 (11)")
                linkRow("person.crop.circle.badge.questionmark", "Contact Support") {
                    sheetText = ("Contact Support",
                        "Delhi Nights - \(store.branch.name)\n\(store.branch.address)\n\(store.storeSettings.statusText)\nPickup only.")
                }
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: Binding(
            get: { sheetText.map { SheetItem(title: $0.title, body: $0.body) } },
            set: { sheetText = $0.map { ($0.title, $0.body) } }
        )) { item in
            VStack(alignment: .leading, spacing: 16) {
                Text(item.title).font(.title3.bold()).foregroundStyle(DN.green)
                ScrollView { Text(item.body).font(.subheadline).foregroundStyle(DN.ink) }
                GoldButton(title: "Close", system: "xmark.circle.fill") { sheetText = nil }
            }
            .padding(20)
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }
    private struct SheetItem: Identifiable {
        let title: String
        let body: String
        var id: String { title }
    }
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline).foregroundStyle(DN.ink)
            content()
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).dnCard()
    }
    private func toggle(_ key: String, _ title: String, _ subtitle: String) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.bold()).foregroundStyle(DN.ink)
                Text(subtitle).font(.caption).foregroundStyle(DN.muted)
            }
            Spacer()
            Toggle("", isOn: Binding(
                get: { store.settingsPrefs[key] ?? false },
                set: { store.setSetting(key, $0) }
            ))
            .labelsHidden().tint(DN.green)
        }
    }
    private func row(_ title: String, _ subtitle: String, _ trailing: String) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.bold()).foregroundStyle(DN.ink)
                Text(subtitle).font(.caption).foregroundStyle(DN.muted).lineLimit(2)
            }
            Spacer()
            Text(trailing).font(.caption.bold()).foregroundStyle(DN.muted).lineLimit(1)
        }
    }
    private func linkRow(_ system: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                TinyIcon(system: system, tint: DN.green)
                Text(title).font(.subheadline.bold()).foregroundStyle(DN.ink)
                Spacer()
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(DN.muted)
            }
        }
        .buttonStyle(.plain)
    }
}
