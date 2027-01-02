import SwiftUI

/// Flutter "Your Cart": items card, Rewards/Gift/Promo card,
/// Proceed to Payment bar. Pickup total has NO delivery fee / tax.
struct CartView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    @State private var showPayment = false
    @State private var promoText = ""
    @State private var giftText = ""
    @State private var now = Date()
    private let tick = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left").font(.headline.bold()).foregroundStyle(.white)
                }
                Spacer()
                Text("Your Cart").font(.title3.bold()).foregroundStyle(.white)
                Spacer()
                Text("\(store.cartCount) items").font(.caption.bold()).foregroundStyle(.white)
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(DN.gold.opacity(0.35), in: Capsule())
            }
            .padding(.horizontal, 16).padding(.vertical, 13)
            .background(DN.green)
            .overlay(alignment: .bottom) { Rectangle().fill(DN.gold).frame(height: 1.5) }

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 15) {
                    if store.storeSettings.loaded {
                        Label(store.storeClosedNow
                              ? "Delhi Nights is currently closed. \(store.storeSettings.statusText). You can still schedule a pickup in opening hours."
                              : "\(store.storeSettings.statusText) · Pickup \(store.storeSettings.prepMinutes + (store.storeSettings.busyMode ? store.storeSettings.busyExtraMinutes : 0)) mins",
                              systemImage: store.storeClosedNow ? "clock.badge.exclamationmark" : "checkmark.circle.fill")
                            .font(.caption.bold())
                            .foregroundStyle(store.storeClosedNow ? .red : DN.green)
                            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                            .background(store.storeClosedNow ? Color.red.opacity(0.08) : DN.green.opacity(0.08),
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    if store.cart.isEmpty {
                        VStack(spacing: 12) {
                            Text("🛍️").font(.system(size: 60))
                            Text("Your cart is empty").font(.headline)
                            Text("Add a dish from the menu.").foregroundStyle(DN.muted)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 60)
                    } else {
                        itemsCard
                        rewardsCard
                    }
                }
                .padding(14).padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.visible)
            .scrollBounceBehavior(.always)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DN.cream)

            if !store.cart.isEmpty {
                Button { showPayment = true } label: {
                    HStack(spacing: 9) {
                        Image(systemName: "creditcard.fill")
                        Text("Proceed to Payment · \(aud(store.total))").fontWeight(.bold)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 16)
                    .background(DN.green, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(DN.gold.opacity(0.8)))
                }
                .padding(14)
                .background(.white)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onReceive(tick) { now = $0 }
        .sheet(isPresented: $showPayment) {
            NavigationStack { PaymentView() }.environmentObject(store)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    private var itemsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Label("Order Items (\(store.cartCount))", systemImage: "fork.knife")
                .font(.headline).foregroundStyle(DN.green)
                .padding(.bottom, 8)
            ForEach(store.cart) { line in
                HStack(spacing: 11) {
                    ThumbImage(imageURL: line.item.imageURL, emoji: line.item.emoji)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(line.quantity) × \(line.item.name)")
                            .font(.subheadline.bold()).lineLimit(1)
                        Text("Food · \(aud(line.item.price)) each")
                            .font(.caption).foregroundStyle(DN.muted)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 6) {
                        Text(aud(line.total)).font(.subheadline.bold())
                        HStack(spacing: 11) {
                            Button { store.setQuantity(line.item, line.quantity - 1, mode: .pickup) } label: {
                                Image(systemName: line.quantity == 1 ? "trash" : "minus")
                                    .foregroundStyle(line.quantity == 1 ? .red : DN.green)
                            }
                            Text("\(line.quantity)").font(.subheadline.bold())
                            Button { store.add(line.item, mode: .pickup) } label: {
                                Image(systemName: "plus").foregroundStyle(DN.green)
                            }
                        }
                        .font(.caption.bold())
                        .padding(.horizontal, 11).padding(.vertical, 7)
                        .overlay(Capsule().stroke(DN.border, lineWidth: 1))
                    }
                }
                .padding(.vertical, 10)
                Divider()
            }
            HStack {
                Text("Items subtotal").font(.subheadline.bold())
                Spacer()
                Text(aud(store.subtotal)).font(.subheadline.bold())
            }
            .padding(.top, 11)
            summaryRows
        }
        .padding(15).dnCard()
    }

    private var summaryRows: some View {
        VStack(spacing: 6) {
            if store.promoDiscount > 0 { row("Promo \(store.appliedPromo?.id ?? "")", "-" + aud(store.promoDiscount), .green) }
            if store.rewardsDiscount > 0 { row("Rewards member money", "-" + aud(store.rewardsDiscount), .green) }
            if store.giftDiscount > 0 { row("Gift card", "-" + aud(store.giftDiscount), .green) }
            row("Pickup fee", "FREE", .green)
            HStack {
                Text("Total (GST included)").font(.headline)
                Spacer()
                Text(aud(store.total)).font(.headline).foregroundStyle(DN.green)
            }
        }
        .padding(.top, 8)
    }

    private func row(_ title: String, _ value: String, _ color: Color) -> some View {
        HStack {
            Text(title).font(.subheadline).foregroundStyle(DN.muted)
            Spacer()
            Text(value).font(.subheadline.bold()).foregroundStyle(color)
        }
    }

    private var rewardsCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            Label("Rewards, Gift Card & Promo", systemImage: "gift.fill")
                .font(.headline).foregroundStyle(DN.green)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Rewards: \(store.rewardPoints) points").font(.subheadline.bold())
                    Spacer()
                    Text("\(min(store.rewardPoints, 200)) / 200").font(.subheadline.bold())
                }
                ProgressView(value: Double(min(store.rewardPoints, 200)), total: 200).tint(DN.green)
                Text(store.rewardPoints >= 200 ? "A$10 member money ready." : "Earn \(200 - store.rewardPoints) more points for A$10 member money.")
                    .font(.caption).foregroundStyle(DN.muted)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Use $10 member money").font(.subheadline)
                        Text("200 of your \(store.rewardPoints) reward points")
                            .font(.caption).foregroundStyle(DN.muted)
                    }
                    Spacer()
                    Toggle("", isOn: $store.useRewards)
                        .labelsHidden()
                        .disabled(store.rewardPoints < 200)
                        .tint(DN.green)
                }
                Text(store.isSignedIn ? "Live points from your account." : "Sample account points until you sign in.")
                    .font(.caption2).foregroundStyle(DN.muted)
            }
            .padding(13)
            .background(DN.cream, in: RoundedRectangle(cornerRadius: 15, style: .continuous))

            HStack {
                Text("Gift card balance").font(.subheadline)
                Spacer()
                Text(aud(store.giftCardBalance)).font(.subheadline.bold())
            }
            HStack(spacing: 9) {
                TextField("Gift card code", text: $giftText)
                    .textInputAutocapitalization(.characters).autocorrectionDisabled()
                    .padding(11).background(DN.cream, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(DN.border))
                Button("Claim") { Task { await store.claimGiftCard(code: giftText) } }
                    .font(.caption.bold()).foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .background(DN.green, in: RoundedRectangle(cornerRadius: 12))
            }
            HStack(spacing: 9) {
                TextField("Promo code", text: $promoText)
                    .textInputAutocapitalization(.characters).autocorrectionDisabled()
                    .padding(11).background(DN.cream, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(DN.border))
                Button("Apply") { store.applyPromoCode(promoText) }
                    .font(.caption.bold()).foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .background(DN.green, in: RoundedRectangle(cornerRadius: 12))
            }

            Text(store.usingSamplePromos ? "Available promo codes (sample)" : "Available promo codes").font(.subheadline.bold())
            ForEach(store.promos) { promo in
                HStack(spacing: 10) {
                    Image(systemName: "tag.fill").foregroundStyle(DN.green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(promo.id) — \(promo.title)").font(.caption.bold()).lineLimit(1)
                        Text(promo.note).font(.caption2).foregroundStyle(DN.muted).lineLimit(1)
                    }
                    Spacer()
                    if store.appliedPromo?.id == promo.id {
                        Button("Remove") { store.removePromo() }
                            .font(.caption.bold()).foregroundStyle(.red)
                    } else {
                        Button("Apply") { store.applyPromo(promo) }
                            .font(.caption.bold()).foregroundStyle(DN.green)
                    }
                }
                .padding(12)
                .background(Color(red: 0.96, green: 0.92, blue: 0.80),
                            in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
        }
        .padding(15).dnCard()
    }
}

/// Flutter "Secure Payment": Almost there card, Your Order, Payment
/// Method (Stripe), Pay now. Pickup total: subtotal minus discounts,
/// pickup FREE, GST included - no delivery fee, no added tax.
struct PaymentView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    @State private var method = "card"
    @State private var placed: Order? = nil
    @State private var pickup = Date().addingTimeInterval(30 * 60)
    @StateObject private var checkout = StripeCheckout()
    @State private var savedCards: [SavedCardRecord] = []
    /// Selected saved card id; nil means use a new card in the sheet.
    @State private var selectedCardId: String? = nil
    @State private var payingSaved = false
    private var selectedCard: SavedCardRecord? {
        savedCards.first { $0.id == selectedCardId }
    }
    @State private var payNote = ""
    /// Paid + verified, but the Firestore order write failed: retry
    /// sending the order without paying again.
    @State private var pendingPaid: (orderId: String, intentId: String)? = nil

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button { dismiss() } label: {
                    Image(systemName: "arrow.left").font(.headline.bold()).foregroundStyle(DN.ink)
                        .padding(9).background(.white, in: Circle())
                }
                Image("DNLogo").resizable().scaledToFit().frame(width: 42, height: 42)
                    .background(.white, in: RoundedRectangle(cornerRadius: 11))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Secure Payment").font(.headline)
                    Text("Delhi Nights checkout").font(.caption).foregroundStyle(DN.muted)
                }
                Spacer()
                Label("SSL", systemImage: "lock.fill").font(.caption.bold()).foregroundStyle(.green)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .overlay(Capsule().stroke(Color.green.opacity(0.5)))
            }
            .padding(14)
            .background(Color(red: 0.98, green: 0.93, blue: 0.89))

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 16) {
                    almostThere
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Your Order").font(.title3.bold())
                            Text("\(store.cartCount) items from Delhi Nights - \(store.branch.name) pickup")
                                .font(.caption).foregroundStyle(DN.muted)
                        }
                        Spacer()
                        Button("Edit items") { dismiss() }.font(.subheadline).foregroundStyle(DN.brown)
                    }
                    orderCard
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Pickup time · \(store.storeSettings.statusText)", systemImage: "clock.fill")
                            .font(.subheadline.bold()).foregroundStyle(DN.green)
                        let slots = store.storeSettings.pickupSlots()
                        if slots.isEmpty {
                            Text("No pickup slots in opening hours today/tomorrow.")
                                .font(.caption).foregroundStyle(.red)
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                                ForEach(slots, id: \.self) { slot in
                                    Button {
                                        pickup = slot; store.pickupTime = slot
                                    } label: {
                                        Text(slot.formatted(date: .omitted, time: .shortened))
                                            .font(.caption.bold())
                                            .foregroundStyle(pickup == slot ? .white : DN.green)
                                            .frame(maxWidth: .infinity).padding(.vertical, 10)
                                            .background(pickup == slot ? DN.green : DN.cream, in: Capsule())
                                            .overlay(Capsule().stroke(DN.border))
                                    }
                                }
                            }
                            Text("Pickup \(pickup.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption).foregroundStyle(DN.muted)
                        }
                    }
                    .padding(14).dnCard()
                    .onAppear {
                        if let first = store.storeSettings.pickupSlots().first, pickup < Date() || !store.storeSettings.isWithinHours(pickup) {
                            pickup = first
                        }
                    }
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Payment Method").font(.title3.bold())
                            Text("Pay securely with Stripe").font(.caption).foregroundStyle(DN.muted)
                        }
                        Spacer()
                        Text("STRIPE").font(.caption.bold()).foregroundStyle(DN.muted)
                    }
                    methodRow(id: "card", label: "Card (Stripe test)", system: "creditcard.fill")
                    if method == "card" {
                        VStack(alignment: .leading, spacing: 9) {
                            if savedCards.isEmpty {
                                Text("No saved cards yet. Pay with a new card below and save it for next time.")
                                    .font(.caption).foregroundStyle(DN.muted)
                            }
                            ForEach(savedCards) { card in
                                savedCardRow(card)
                            }
                            newCardRow
                        }
                        .padding(13).frame(maxWidth: .infinity, alignment: .leading).dnCard()
                    }
                    methodRow(id: "counter", label: "Pay at Counter", system: "banknote.fill")
                    Text(store.isSignedIn
                         ? "Real Stripe test payment via the Delhi Nights payment server. The server verifies the payment before the order is sent to Admin as paid. Test card 4000 0003 6000 0006 (AU), any future expiry/CVC. No live money."
                         : "Sign in from Profile first so the order reaches Admin.")
                        .font(.caption2).foregroundStyle(DN.muted)
                    if !payNote.isEmpty {
                        Text(payNote).font(.caption.bold()).foregroundStyle(.red)
                    }
                    if pendingPaid != nil {
                        Button("Retry sending paid order (do not pay again)") {
                            Task { await sendPaidOrder() }
                        }
                        .font(.subheadline.bold()).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                        .background(DN.green, in: Capsule())
                    }
                }
                .padding(15).padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.visible)
            .scrollBounceBehavior(.always)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(red: 0.99, green: 0.96, blue: 0.93))

            Button {
                Task { await payOrPlace() }
            } label: {
                HStack {
                    Label(checkout.busy || payingSaved ? "Processing payment..."
                          : (method == "card"
                             ? (selectedCard.map { "Pay \($0.brand.capitalized) ···· \($0.last4)" }
                                ?? "Pay with new card (Stripe test)")
                             : "Place pickup order"),
                          systemImage: "lock.fill").fontWeight(.bold)
                    Spacer()
                    Text(aud(store.total)).fontWeight(.black)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 20).padding(.vertical, 17)
                .background(DN.brown, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            }
            .disabled(store.cart.isEmpty || checkout.busy || payingSaved || pendingPaid != nil)
            .padding(14)
            .background(.white)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .stripeSheet(checkout)
        .task {
            if store.isSignedIn {
                savedCards = (try? await StripeService.shared.savedCards()) ?? []
                // Default card selected first, like Flutter checkout.
                selectedCardId = savedCards.first(where: \.isDefault)?.id
                    ?? savedCards.first?.id
            }
        }
        .sheet(item: $placed) { order in
            PaymentSuccessView(order: order).environmentObject(store)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    private func payOrPlace() async {
        payNote = ""
        if method != "card" {
            placed = await store.placePickupOrder(pickupTime: pickup,
                                                  paymentMethod: "Pay at Counter")
            return
        }
        guard store.isSignedIn else {
            payNote = "Sign in from Profile first so the paid order reaches Admin."
            return
        }
        let cents = Int((store.total * 100).rounded())
        if cents == 0 {
            // Fully covered by rewards / gift card: no Stripe charge.
            placed = await store.placePickupOrder(pickupTime: pickup,
                                                  paymentMethod: "Rewards / Gift card")
            return
        }
        guard cents >= 50 else {
            payNote = "Stripe minimum is A$0.50. Use Pay at Counter for this total."
            return
        }
        let orderId = FirestoreDocId.make()
        if let card = selectedCard {
            payingSaved = true
            defer { payingSaved = false }
            do {
                let data = try await StripeService.shared.payWithSavedCard(
                    cardId: card.id, amountCents: cents, orderId: orderId,
                    branchId: store.branch.id,
                    email: store.signedInEmail ?? "",
                    name: store.customerName.isEmpty ? store.signedInName : store.customerName)
                await verifyAndSend(data, orderId: orderId)
            } catch {
                payNote = error.localizedDescription
            }
            return
        }
        checkout.onMessage = { payNote = $0 }
        checkout.onCompleted = { data in
            Task { await verifyAndSend(data, orderId: orderId) }
        }
        await checkout.pay(amountCents: cents, orderId: orderId,
                           branchId: store.branch.id,
                           email: store.signedInEmail ?? "",
                           name: store.customerName.isEmpty ? store.signedInName : store.customerName)
    }

    private func verifyAndSend(_ data: StripeSheetData, orderId: String) async {
        do {
            try await StripeService.shared.verifyPaid(data, expectOrderId: orderId)
        } catch {
            payNote = error.localizedDescription
            return
        }
        pendingPaid = (orderId: orderId, intentId: data.paymentIntentId)
        await sendPaidOrder()
    }

    private func sendPaidOrder() async {
        guard let pendingPaid else { return }
        let order = await store.placePickupOrder(
            pickupTime: pickup,
            paymentMethod: "Card (Stripe test)",
            stripePaymentIntentId: pendingPaid.intentId,
            orderId: pendingPaid.orderId)
        if let order {
            self.pendingPaid = nil
            placed = order
        } else {
            payNote = "Payment verified, but sending the order failed. Tap Retry sending paid order - do not pay again."
        }
    }

    private var almostThere: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "fork.knife").font(.headline).foregroundStyle(.white)
                    .padding(11).background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Almost there").font(.headline).foregroundStyle(.white)
                    Text("Confirm payment to send your order to the kitchen.")
                        .font(.caption).foregroundStyle(.white.opacity(0.85))
                }
            }
            Divider().overlay(.white.opacity(0.35))
            HStack {
                Label("Order", systemImage: "checkmark.circle.fill")
                Spacer()
                Label("Payment", systemImage: "circle.circle.fill")
                Spacer()
                Label("Prep next", systemImage: "clock")
            }
            .font(.caption.bold()).foregroundStyle(.white)
        }
        .padding(17)
        .background(DN.brown, in: RoundedRectangle(cornerRadius: 21, style: .continuous))
    }

    private var orderCard: some View {
        VStack(spacing: 0) {
            ForEach(store.cart) { line in
                HStack(spacing: 11) {
                    ThumbImage(imageURL: line.item.imageURL, emoji: line.item.emoji, size: 56)
                    Text("\(line.quantity)x").font(.caption.bold()).foregroundStyle(DN.brown)
                        .padding(.horizontal, 7).padding(.vertical, 4)
                        .background(DN.brown.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(line.item.name).font(.subheadline.bold()).lineLimit(1)
                        Text("\(aud(line.item.price)) each").font(.caption).foregroundStyle(DN.muted)
                    }
                    Spacer()
                    Text(aud(line.total)).font(.subheadline.bold())
                }
                .padding(.vertical, 10)
                Divider()
            }
            VStack(spacing: 7) {
                totalRow("Subtotal", aud(store.subtotal))
                if store.promoDiscount > 0 { totalRow("Promo discount", "-" + aud(store.promoDiscount)) }
                if store.rewardsDiscount > 0 { totalRow("Rewards member money", "-" + aud(store.rewardsDiscount)) }
                if store.giftDiscount > 0 { totalRow("Gift card", "-" + aud(store.giftDiscount)) }
                totalRow("Pickup fee", "FREE")
                Divider()
                HStack {
                    Text("Total").font(.headline)
                    Spacer()
                    Text(aud(store.total)).font(.headline).foregroundStyle(DN.brown)
                }
                Text("GST included in prices. Pickup only - no delivery fee.")
                    .font(.caption2).foregroundStyle(DN.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, 11)
        }
        .padding(15).dnCard()
    }

    private func totalRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.subheadline).foregroundStyle(DN.muted)
            Spacer()
            Text(value).font(.subheadline.bold())
        }
    }

    private func savedCardRow(_ card: SavedCardRecord) -> some View {
        Button { selectedCardId = card.id } label: {
            HStack(spacing: 11) {
                Image(systemName: selectedCardId == card.id
                      ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(DN.green)
                Text(card.brand.uppercased())
                    .font(.caption2.bold()).foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .background(DN.green, in: RoundedRectangle(cornerRadius: 6))
                VStack(alignment: .leading, spacing: 2) {
                    Text("···· \(card.last4)").font(.subheadline.bold()).foregroundStyle(DN.ink)
                    Text("Expires \(card.expMonth)/\(card.expYear)")
                        .font(.caption).foregroundStyle(DN.muted)
                }
                Spacer()
                if card.isDefault {
                    Text("Default").font(.caption2.bold()).foregroundStyle(DN.green)
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .background(DN.gold.opacity(0.25), in: Capsule())
                }
            }
            .padding(12)
            .background(selectedCardId == card.id ? DN.cream : .white,
                        in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 13)
                .stroke(selectedCardId == card.id ? DN.green : DN.border,
                        lineWidth: selectedCardId == card.id ? 1.6 : 1))
        }
        .buttonStyle(.plain)
    }

    private var newCardRow: some View {
        Button { selectedCardId = nil } label: {
            HStack(spacing: 11) {
                Image(systemName: selectedCardId == nil
                      ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(DN.green)
                Image(systemName: "plus.circle.fill").foregroundStyle(DN.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Use a new card").font(.subheadline.bold()).foregroundStyle(DN.ink)
                    Text("Enter card in Stripe sheet, save it for next time")
                        .font(.caption).foregroundStyle(DN.muted)
                }
                Spacer()
            }
            .padding(12)
            .background(selectedCardId == nil ? DN.cream : .white,
                        in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 13)
                .stroke(selectedCardId == nil ? DN.green : DN.border,
                        lineWidth: selectedCardId == nil ? 1.6 : 1))
        }
        .buttonStyle(.plain)
    }

    private func methodRow(id: String, label: String, system: String) -> some View {
        Button { method = id } label: {
            HStack(spacing: 11) {
                Image(systemName: method == id ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(DN.green)
                Text(label).font(.subheadline.bold()).foregroundStyle(DN.ink).lineLimit(1)
                Spacer()
                Image(systemName: system).foregroundStyle(DN.muted)
            }
            .padding(15)
            .background(.white, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 15)
                .stroke(method == id ? DN.green : DN.border, lineWidth: method == id ? 1.6 : 1))
        }
    }
}

/// Flutter success: green tick, Payment Successful, rate, comment,
/// Submit review, Start New Order, Logout.
struct PaymentSuccessView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    let order: Order
    @State private var rating = 5
    @State private var comment = ""
    @State private var pop = false

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(spacing: 17) {
                Image(systemName: "checkmark")
                    .font(.system(size: 52, weight: .black)).foregroundStyle(.white)
                    .frame(width: 108, height: 108)
                    .background(Color.green, in: Circle())
                    .scaleEffect(pop ? 1 : 0.5)
                    .animation(.spring(response: 0.55, dampingFraction: 0.55), value: pop)
                    .padding(.top, 34)
                Text(order.paymentMethod == "Pay at Counter" ? "Order Placed!" : "Payment Successful!")
                    .font(.title2.bold()).foregroundStyle(.green)
                Text(order.paymentMethod == "Pay at Counter"
                     ? "Pay at the counter when you pick up."
                     : "Stripe test payment verified on the server - no live money was charged.")
                    .foregroundStyle(DN.muted)
                Text("\(order.id) · \(aud(order.total)) · \(order.paymentMethod)\nPickup \(order.pickupTime.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption).foregroundStyle(DN.muted).multilineTextAlignment(.center)
                Text("Rate your experience").font(.headline).padding(.top, 8)
                HStack(spacing: 10) {
                    ForEach(1...5, id: \.self) { star in
                        Button { rating = star } label: {
                            Image(systemName: "star.fill").font(.title2)
                                .foregroundStyle(star <= rating ? DN.orange : DN.border)
                        }
                    }
                }
                TextField("Comment (optional)", text: $comment, axis: .vertical)
                    .lineLimit(2...4)
                    .padding(13)
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(DN.border))
                Button("Submit review") {
                    Task { await store.submitReview(rating: rating, comment: comment, orderId: order.id) }
                }
                .font(.caption.bold()).foregroundStyle(DN.green)
                .padding(.horizontal, 18).padding(.vertical, 9)
                .background(DN.green.opacity(0.12), in: Capsule())

                Button {
                    dismiss()
                    store.showCart = false
                    store.tab = 2
                } label: {
                    Label("Start New Order", systemImage: "cart.fill").fontWeight(.bold)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                        .background(DN.orange, in: Capsule())
                }
                Button {
                    store.signOut()
                    dismiss()
                    store.showCart = false
                    store.tab = 5
                } label: {
                    Label("Logout", systemImage: "rectangle.portrait.and.arrow.right")
                        .fontWeight(.bold).foregroundStyle(DN.orange)
                        .frame(maxWidth: .infinity).padding(.vertical, 15)
                        .overlay(Capsule().stroke(DN.border))
                }
            }
            .padding(24).padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.visible)
        .scrollBounceBehavior(.always)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.white)
        .onAppear { pop = true }
    }
}
