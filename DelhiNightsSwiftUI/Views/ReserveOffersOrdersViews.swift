import SwiftUI

struct ReserveView: View {
    @EnvironmentObject var store: AppStore
    @State private var date = Date().addingTimeInterval(24 * 3600)
    @State private var guests = 2
    @State private var duration = 1.5
    @State private var payment = "Pay at Counter"
    @State private var confirmed = false
    @State private var specialRequests = ""
    @State private var showQR = false
    @StateObject private var checkout = StripeCheckout()
    @State private var payNote = ""
    @State private var pendingPaid: (reservationId: String, intentId: String)? = nil
    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 12) {
                if let table = store.selectedTable {
                    Label("Table \(table) selected from QR at \(store.branch.name)", systemImage: "qrcode.viewfinder")
                        .font(.subheadline.bold()).foregroundStyle(DN.green)
                        .padding(13).frame(maxWidth: .infinity, alignment: .leading).dnCard()
                }
                VStack(spacing: 14) {
                    DatePicker("Date and time", selection: $date, in: Date()...,
                               displayedComponents: [.date, .hourAndMinute])
                    Label(store.storeSettings.statusText, systemImage: "clock.fill")
                        .font(.caption.bold()).foregroundStyle(DN.green)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack {
                        Text("Guests").font(.subheadline.bold())
                        Spacer()
                        HStack(spacing: 12) {
                            Button { guests = max(1, guests - 1) } label: { Image(systemName: "minus") }
                            Text("\(guests)").font(.headline).frame(minWidth: 20)
                            Button { guests = min(8, guests + 1) } label: { Image(systemName: "plus") }
                        }
                        .font(.subheadline.bold()).foregroundStyle(.white)
                        .padding(.horizontal, 13).padding(.vertical, 9)
                        .background(DN.green, in: Capsule())
                    }
                    Picker("Duration", selection: $duration) {
                        Text("1 hour").tag(1.0)
                        Text("1.5 hours").tag(1.5)
                        Text("2 hours").tag(2.0)
                    }.pickerStyle(.segmented)
                    Picker("Payment", selection: $payment) {
                        Text("Pay at Counter").tag("Pay at Counter")
                        Text("Pay Now (Stripe test)").tag("Pay Now")
                    }.pickerStyle(.segmented)
                }
                .padding(16).dnCard()

                VStack(alignment: .leading, spacing: 11) {
                    HStack {
                        Label("Select Table", systemImage: "chair.fill")
                            .font(.headline).foregroundStyle(DN.green)
                        Spacer()
                        Button { showQR = true } label: {
                            Label("Scan QR", systemImage: "qrcode.viewfinder")
                                .font(.caption.bold()).foregroundStyle(.white)
                                .padding(.horizontal, 13).padding(.vertical, 8)
                                .background(DN.green, in: Capsule())
                        }
                    }
                    Text("Select one or more tables. Total capacity must cover your party. Booked tables cannot be selected.\(store.tables.isEmpty ? " (sample tables until live load)" : "")")
                        .font(.caption).foregroundStyle(DN.muted)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                        ForEach(store.branchTables) { table in
                            let locked = store.isTableLocked(table.number, date: date)
                            let selected = store.selectedTables.contains(table.number)
                            Button {
                                if selected { store.selectedTables.remove(table.number) }
                                else { store.selectedTables.insert(table.number) }
                            } label: {
                                Text(locked ? "Table \(table.number) booked" : "Table \(table.number) (\(table.capacity))")
                                    .font(.caption.bold()).lineLimit(1)
                                    .foregroundStyle(selected ? .white : (locked ? DN.muted : DN.green))
                                    .frame(maxWidth: .infinity).padding(.vertical, 11)
                                    .background(selected ? DN.green : DN.cream, in: Capsule())
                                    .overlay(Capsule().stroke(selected ? DN.gold : DN.border))
                            }
                            .disabled(locked)
                            .opacity(locked ? 0.5 : 1)
                        }
                    }
                    let capacity = store.branchTables.filter { store.selectedTables.contains($0.number) }.reduce(0) { $0 + $1.capacity }
                    Text(capacity >= guests && capacity > 0
                         ? "Seats \(capacity) for \(guests) guests ✓"
                         : "Selected capacity \(capacity) / \(guests) guests")
                        .font(.caption.bold()).foregroundStyle(capacity >= guests && capacity > 0 ? DN.green : .red)
                }
                .padding(16).dnCard()

                VStack(alignment: .leading, spacing: 11) {
                    HStack {
                        Label("Pre-order Items (\(store.reserveCartCount))", systemImage: "fork.knife")
                            .font(.headline).foregroundStyle(DN.green)
                        Spacer()
                        Button("Browse Menu") { store.cartMode = .reserve; store.tab = 0 }
                            .font(.caption.bold()).foregroundStyle(.white)
                            .padding(.horizontal, 15).padding(.vertical, 9)
                            .background(DN.green, in: Capsule())
                    }
                    if store.reserveCart.isEmpty {
                        Text("Add items, we keep them ready when you arrive.")
                            .font(.caption).foregroundStyle(DN.muted)
                    } else {
                        ForEach(store.reserveCart) { line in
                            HStack(spacing: 11) {
                                ThumbImage(imageURL: line.item.imageURL, emoji: line.item.emoji)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(line.quantity) × \(line.item.name)").font(.subheadline.bold()).lineLimit(1)
                                    Text(aud(line.total)).font(.caption).foregroundStyle(DN.muted)
                                }
                                Spacer()
                                StepperControl(item: line.item, mode: .reserve)
                            }
                        }
                        Divider()
                        HStack {
                            Text("Items subtotal").font(.subheadline.bold())
                            Spacer()
                            Text(aud(store.reserveSubtotal)).font(.subheadline.bold())
                        }
                        HStack {
                            Text("Payable (GST included, pickup/table fee FREE)").font(.caption).foregroundStyle(DN.muted)
                            Spacer()
                            Text(aud(store.reserveTotal)).font(.headline).foregroundStyle(DN.green)
                        }
                    }
                    TextField("Special Requests (Optional)", text: $specialRequests, axis: .vertical)
                        .lineLimit(1...3).padding(12)
                        .background(DN.cream, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(DN.border))
                }
                .padding(16).dnCard()

                Text(store.firebaseConfigured ? (store.isSignedIn ? "Signed in: reservation + table locks write live to Firestore for Admin." : "Sign in from Profile first so the reservation reaches Admin.") : "Firebase setup pending. Trial booking only.")
                    .font(.caption).foregroundStyle(DN.muted)

                if !payNote.isEmpty {
                    Text(payNote).font(.caption.bold()).foregroundStyle(.red)
                }
                if pendingPaid != nil {
                    Button("Retry sending paid reservation (do not pay again)") {
                        Task { await sendPaidReservation() }
                    }
                    .font(.subheadline.bold()).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 13)
                    .background(DN.green, in: Capsule())
                }
                GoldButton(title: checkout.busy ? "Opening Stripe..." : "Reserve Table",
                           system: "calendar.badge.checkmark") {
                    Task { await reserveOrPay() }
                }
            }
            .padding(14).padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.visible)
        .scrollBounceBehavior(.always)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DN.cream)
        .stripeSheet(checkout)
        .sheet(isPresented: $showQR) {
            QRScannerView().environmentObject(store)
                .presentationDetents([.large]).presentationDragIndicator(.visible)
        }
        .alert(store.firebaseConfigured && store.isSignedIn ? "Reservation sent to Admin" : "Reservation details saved (trial)", isPresented: $confirmed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("\(guests) guests at \(store.branch.name), \(date.formatted(date: .abbreviated, time: .shortened)), \(payment).")
        }
    }
}

extension ReserveView {
    private func reserveOrPay() async {
        payNote = ""
        let chosen = store.branchTables.filter { store.selectedTables.contains($0.number) }
        if payment != "Pay Now" {
            confirmed = await store.reserveTable(
                date: date, guests: guests, durationHours: duration, payment: payment,
                tables: chosen, specialRequests: specialRequests)
            return
        }
        guard store.isSignedIn else {
            payNote = "Sign in from Profile first so the paid reservation reaches Admin."
            return
        }
        guard !store.reserveCart.isEmpty else {
            payNote = "Add pre-order items first, or choose Pay at Counter."
            return
        }
        let cents = Int((store.reserveTotal * 100).rounded())
        if cents == 0 {
            confirmed = await store.reserveTable(
                date: date, guests: guests, durationHours: duration, payment: payment,
                tables: chosen, specialRequests: specialRequests)
            return
        }
        guard cents >= 50 else {
            payNote = "Stripe minimum is A$0.50. Use Pay at Counter for this total."
            return
        }
        let reservationId = FirestoreDocId.make()
        checkout.onMessage = { payNote = $0 }
        checkout.onCompleted = { data in
            Task {
                do {
                    try await StripeService.shared.verifyPaid(data)
                    pendingPaid = (reservationId: reservationId,
                                   intentId: data.paymentIntentId)
                    await sendPaidReservation()
                } catch {
                    payNote = error.localizedDescription
                }
            }
        }
        await checkout.pay(amountCents: cents, reservationId: reservationId,
                           branchId: store.branch.id,
                           email: store.signedInEmail ?? "",
                           name: store.customerName.isEmpty ? store.signedInName : store.customerName)
    }

    private func sendPaidReservation() async {
        guard let pendingPaid else { return }
        let ok = await store.reserveTable(
            date: date, guests: guests, durationHours: duration, payment: "Pay Now",
            tables: store.branchTables.filter { store.selectedTables.contains($0.number) },
            specialRequests: specialRequests,
            stripePaymentIntentId: pendingPaid.intentId,
            reservationId: pendingPaid.reservationId)
        if ok {
            self.pendingPaid = nil
            confirmed = true
        } else {
            payNote = "Payment verified, but sending the reservation failed. Tap Retry - do not pay again."
        }
    }
}

/// Flutter Offers tab: Special Offers grid + promo codes + special deals.
struct OffersView: View {
    @EnvironmentObject var store: AppStore
    var embedded = false
    var body: some View {
        VStack(spacing: 0) {
            if !embedded { DNHeader(title: "Special Offers") }
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 15) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Special Offers").font(.title3.bold()).foregroundStyle(.white)
                            Text("\(store.menu.filter(\.isSpecialOffer).count) items on offer")
                                .font(.caption).foregroundStyle(.white.opacity(0.85))
                        }
                        Spacer()
                        Button("View All") { store.tab = 0 }
                            .font(.caption.bold()).foregroundStyle(DN.green)
                            .padding(.horizontal, 15).padding(.vertical, 9)
                            .background(.white, in: Capsule())
                    }
                    .padding(16)
                    .background(DN.green, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 13) {
                        ForEach(store.menu.filter(\.isSpecialOffer).isEmpty ? Array(store.menu.prefix(4)) : store.menu.filter(\.isSpecialOffer)) { item in DishCard(item: item, mode: .pickup) }
                    }
                    Text("Promo codes").font(.title3.bold())
                    ForEach(store.promos) { promo in
                        HStack(spacing: 11) {
                            TinyIcon(system: "ticket.fill", tint: .orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(promo.id) — \(promo.title)").font(.caption.bold()).lineLimit(1)
                                Text(promo.note).font(.caption2).foregroundStyle(DN.muted).lineLimit(1)
                            }
                            Spacer()
                            Button(store.appliedPromo?.id == promo.id ? "Applied" : "Apply") {
                                store.applyPromo(promo)
                                if store.cartCount > 0 { store.showCart = true }
                            }
                            .font(.caption.bold()).foregroundStyle(DN.green)
                        }
                        .padding(13).dnCard()
                    }
                    Text("Special deals").font(.title3.bold())
                    ForEach(store.deals) { deal in
                        HStack(spacing: 14) {
                            Text(deal.emoji).font(.system(size: 44))
                                .frame(width: 74, height: 74)
                                .background(LinearGradient(colors: [DN.gold.opacity(0.35), DN.cream], startPoint: .top, endPoint: .bottom),
                                            in: RoundedRectangle(cornerRadius: 17))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(deal.kind.uppercased()).font(.caption2.bold()).foregroundStyle(DN.gold)
                                Text(deal.title).font(.headline).lineLimit(2)
                                Text(deal.detail).font(.caption).foregroundStyle(DN.muted).lineLimit(2)
                                Text(aud(deal.price)).font(.headline).foregroundStyle(DN.green)
                            }
                            Spacer()
                            Button {
                                store.add(MenuItem(id: "deal-\(deal.id)", name: deal.title,
                                                   detail: deal.detail, price: deal.price,
                                                   category: deal.kind, imageURL: deal.imageURL,
                                                   emoji: deal.emoji), mode: .pickup)
                                store.showCart = true
                            } label: {
                                Image(systemName: "plus").font(.headline.bold()).foregroundStyle(.white)
                                    .frame(width: 38, height: 38).background(DN.green, in: Circle())
                            }
                        }
                        .padding(13).dnCard().tilt3D()
                    }
                    Text(store.usingSampleDeals ? "Sample deals - live special_deals need the Firestore rules publish, same as Flutter." : "Live deals from Admin.")
                    Text("Popular Dishes").font(.title3.bold())
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 13) {
                        ForEach(store.menu.filter(\.isPopular).isEmpty ? Array(store.menu.prefix(4)) : store.menu.filter(\.isPopular)) { item in DishCard(item: item, mode: .pickup) }
                    }
                        .font(.caption).foregroundStyle(DN.muted)
                }
                .padding(14).padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.visible)
        .scrollBounceBehavior(.always)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DN.cream)
        }
    }
}

/// Flutter Reorder tab: order cards, editable quantities, Total, Reorder.
struct OrdersView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        VStack(spacing: 0) {
            DNHeader(title: "Reorder")
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 15) {
                    if !store.isSignedIn {
                        Label(store.firebaseConfigured ? "Sign in to see your live Firestore orders." : "Sample order history until Firebase setup + sign-in.",
                              systemImage: "info.circle.fill")
                            .font(.caption2).foregroundStyle(DN.muted)
                    }
                    if store.orders.isEmpty {
                        VStack(spacing: 12) {
                            Text("🧾").font(.system(size: 58))
                            Text("No orders yet").font(.headline)
                            Text("Your pickup orders and reorder will show here.").foregroundStyle(DN.muted)
                        }.frame(maxWidth: .infinity).padding(.vertical, 60)
                    }
                    ForEach(store.orders) { order in
                        ReorderCard(order: order)
                    }
                    ScrollTestFooter()
                }
                .padding(14).padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.visible)
        .scrollBounceBehavior(.always)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DN.cream)
        }
    }
}

struct ReorderCard: View {
    @EnvironmentObject var store: AppStore
    let order: Order
    @State private var quantities: [Int] = []

    private var itemsTotal: Double {
        zip(order.items, quantities).reduce(0) { $0 + $1.0.price * Double($1.1) }
    }
    private var quantitiesUnchanged: Bool {
        quantities.isEmpty || quantities == order.items.map(\.quantity)
    }
    /// Payable total matches Admin/POS totalAmount: items minus
    /// promo/rewards/gift discount. Edited quantities are a new
    /// reorder, so they show the plain items total instead.
    private var discount: Double {
        if order.discountAmount > 0 { return order.discountAmount }
        let items = order.items.reduce(0) { $0 + $1.price * Double($1.quantity) }
        return max(0, items - order.total)
    }
    private var total: Double {
        quantitiesUnchanged && order.total > 0 ? order.total : itemsTotal
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Label("Order #\(order.id)", systemImage: "doc.text")
                    .font(.headline)
                Spacer()
                Text(order.status.label).font(.caption.bold()).foregroundStyle(.green)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Color.green.opacity(0.14), in: Capsule())
            }
            Label(order.createdAt.formatted(date: .numeric, time: .omitted), systemImage: "calendar")
                .font(.caption.bold()).foregroundStyle(DN.muted)
                .padding(.top, 7)
            StatusTimeline(status: order.status).padding(.top, 11)
            Divider().padding(.vertical, 11)
            ForEach(Array(order.items.enumerated()), id: \.offset) { index, line in
                HStack(spacing: 11) {
                    ThumbImage(imageURL: line.imageURL, emoji: line.emoji)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(quantities.indices.contains(index) ? quantities[index] : line.quantity) × \(line.name)")
                            .font(.subheadline.bold()).lineLimit(1)
                        Text("Food · \(aud(line.price)) each").font(.caption).foregroundStyle(DN.muted)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 6) {
                        Text(aud(line.price * Double(quantities.indices.contains(index) ? quantities[index] : line.quantity)))
                            .font(.caption.bold()).foregroundStyle(DN.muted)
                        HStack(spacing: 11) {
                            Button {
                                if quantities.indices.contains(index) { quantities[index] = max(0, quantities[index] - 1) }
                            } label: { Image(systemName: "minus").foregroundStyle(DN.green) }
                            Text("\(quantities.indices.contains(index) ? quantities[index] : line.quantity)")
                                .font(.subheadline.bold())
                            Button {
                                if quantities.indices.contains(index) { quantities[index] += 1 }
                            } label: { Image(systemName: "plus").foregroundStyle(DN.green) }
                        }
                        .font(.caption.bold())
                        .padding(.horizontal, 11).padding(.vertical, 7)
                        .overlay(Capsule().stroke(DN.border, lineWidth: 1))
                    }
                }
                .padding(.vertical, 7)
            }
            Divider().padding(.vertical, 11)
            if quantitiesUnchanged && discount > 0.005 {
                HStack {
                    Text("Subtotal").font(.caption).foregroundStyle(DN.muted)
                    Spacer()
                    Text(aud(order.subtotal > 0 ? order.subtotal : total + discount))
                        .font(.caption).foregroundStyle(DN.muted)
                }.padding(.bottom, 3)
                HStack {
                    Text(order.promoCode.isEmpty ? "Discount" : "Discount (\(order.promoCode))")
                        .font(.caption).foregroundStyle(.green)
                    Spacer()
                    Text("-" + aud(discount)).font(.caption.bold()).foregroundStyle(.green)
                }.padding(.bottom, 7)
            }
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(quantitiesUnchanged ? "Total payable" : "Reorder total")
                        .font(.caption).foregroundStyle(DN.muted)
                    Text(aud(total)).font(.headline)
                }
                Spacer()
                Button {
                    store.reorder(items: zip(order.items, quantities).map { ($0.0, $0.1) })
                    if store.cartCount > 0 { store.showCart = true }
                } label: {
                    Text("Reorder").font(.subheadline.bold()).foregroundStyle(.white)
                        .padding(.horizontal, 26).padding(.vertical, 12)
                        .background(DN.green, in: Capsule())
                }
            }
        }
        .padding(15).dnCard()
        .onAppear { if quantities.isEmpty { quantities = order.items.map(\.quantity) } }
    }
}

struct StatusTimeline: View {
    let status: OrderStatus
    private let steps = ["Placed", "Confirmed", "Preparing", "Ready", "Done"]
    var body: some View {
        HStack(spacing: 0) {
            ForEach(steps.indices, id: \.self) { i in
                VStack(spacing: 5) {
                    Image(systemName: i <= status.step ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(i <= status.step ? DN.green : DN.border)
                    Text(steps[i]).font(.caption2).foregroundStyle(i <= status.step ? DN.green : DN.muted)
                }
                .frame(maxWidth: .infinity)
                if i < steps.count - 1 {
                    Rectangle().fill(i < status.step ? DN.gold : DN.border)
                        .frame(height: 3).offset(y: -11)
                }
            }
        }
    }
}
