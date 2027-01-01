import SwiftUI

struct CartView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BranchBar()
                if store.cart.isEmpty {
                    VStack(spacing: 12) {
                        Text("🛍️").font(.system(size: 64))
                        Text("Your pickup bag is empty").font(.headline)
                        Text("Add a dish from the menu.").foregroundStyle(DN.muted)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 60)
                } else {
                    VStack(spacing: 0) {
                        ForEach(store.cart) { line in
                            HStack(spacing: 12) {
                                Text(line.item.emoji).font(.system(size: 34))
                                    .frame(width: 52, height: 52)
                                    .background(DN.cream, in: RoundedRectangle(cornerRadius: 14))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(line.item.name).font(.subheadline.bold()).lineLimit(1)
                                    Text(aud(line.item.price)).font(.caption).foregroundStyle(DN.muted)
                                }
                                Spacer()
                                StepperControl(item: line.item)
                                Text(aud(line.total)).font(.subheadline.bold()).frame(width: 72, alignment: .trailing)
                            }
                            .padding(.vertical, 11)
                            if line.id != store.cart.last?.id { Divider() }
                        }
                    }
                    .padding(.horizontal, 14)
                    .dnCard()

                    HStack {
                        TextField("Promo code (try WELCOME10)", text: $store.promoCode)
                            .textInputAutocapitalization(.characters)
                            .padding(12).background(.white, in: RoundedRectangle(cornerRadius: 13))
                            .overlay(RoundedRectangle(cornerRadius: 13).stroke(DN.border))
                        Button("Apply") { store.applyPromo() }
                            .font(.subheadline.bold()).foregroundStyle(.white)
                            .padding(.horizontal, 18).padding(.vertical, 13)
                            .background(DN.green, in: RoundedRectangle(cornerRadius: 13))
                    }

                    VStack(spacing: 8) {
                        row("Subtotal", aud(store.subtotal))
                        if store.promoDiscount > 0 { row("Promo", "-" + aud(store.promoDiscount)) }
                        row("Pickup fee", "FREE")
                        Divider()
                        row("Total", aud(store.total), bold: true)
                        Text("Rewards: about \(Int(store.subtotal)) pts on this order · balance \(store.rewardPoints) pts = \(aud(store.memberMoney)) member money")
                            .font(.caption).foregroundStyle(DN.muted)
                    }
                    .padding(16).dnCard()

                    NavigationLink { CheckoutView() } label: {
                        Text("Checkout · \(aud(store.total))").fontWeight(.bold).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).padding(.vertical, 16)
                            .background(LinearGradient(colors: [DN.green, DN.deepGreen], startPoint: .topLeading, endPoint: .bottomTrailing),
                                        in: RoundedRectangle(cornerRadius: 16))
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(DN.gold.opacity(0.7)))
                    }
                }
            }
            .padding(16).padding(.bottom, 86)
        }
        .background(DN.cream)
        .navigationTitle("Pickup Bag")
    }
    private func row(_ title: String, _ value: String, bold: Bool = false) -> some View {
        HStack {
            Text(title).font(bold ? .headline : .subheadline)
            Spacer()
            Text(value).font(bold ? .headline : .subheadline)
        }
    }
}

struct CheckoutView: View {
    @EnvironmentObject var store: AppStore
    @State private var pickup = Date().addingTimeInterval(30 * 60)
    @State private var payment = "Pay at Counter"
    @State private var placed: Order? = nil
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Pickup from \(store.branch.name)").font(.headline)
                Text(store.branch.address).font(.caption).foregroundStyle(DN.muted)
                VStack(spacing: 12) {
                    TextField("Your name", text: $store.customerName)
                    TextField("Mobile 04xx xxx xxx", text: $store.customerMobile)
                        .keyboardType(.phonePad)
                    DatePicker("Pickup time", selection: $pickup, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                }
                .padding(16).dnCard()
                .textFieldStyle(.roundedBorder)

                Text("Payment").font(.headline)
                ForEach(["Pay at Counter", "Card (test mode - setup pending)"], id: \.self) { option in
                    Button { payment = option } label: {
                        HStack {
                            TinyIcon(system: option.hasPrefix("Pay") ? "banknote.fill" : "creditcard.fill",
                                     tint: option.hasPrefix("Pay") ? .green : .blue)
                            Text(option).foregroundStyle(DN.ink)
                            Spacer()
                            Image(systemName: payment == option ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(DN.green)
                        }
                        .padding(14).dnCard()
                    }
                }
                Text("Card payment uses the existing Stripe test server. Native Stripe iOS SDK wiring is pending - Pay at Counter works for this trial. No live money.")
                    .font(.caption).foregroundStyle(DN.muted)

                GoldButton(title: "Place Pickup Order · \(aud(store.total))", system: "bag.fill") {
                    store.saveProfile()
                    placed = store.placePickupOrder(pickupTime: pickup, paymentMethod: payment)
                }
                .disabled(store.cart.isEmpty)
            }
            .padding(16).padding(.bottom, 40)
        }
        .background(DN.cream)
        .navigationTitle("Checkout")
        .sheet(item: $placed) { order in
            OrderSuccessView(order: order)
        }
    }
}

struct OrderSuccessView: View {
    let order: Order
    @Environment(\.dismiss) var dismiss
    @State private var pop = false
    var body: some View {
        VStack(spacing: 18) {
            Text("🎉").font(.system(size: 76))
                .scaleEffect(pop ? 1.15 : 0.6)
                .rotation3DEffect(.degrees(pop ? 18 : -18), axis: (x: 0.4, y: 1, z: 0))
                .animation(.spring(response: 0.55, dampingFraction: 0.5), value: pop)
            Text("Order placed").font(.title.bold())
            Text("\(order.id) · \(aud(order.total)) · \(order.paymentMethod)")
                .foregroundStyle(DN.muted)
            Text("Pickup \(order.pickupTime.formatted(date: .abbreviated, time: .shortened))")
                .font(.headline).foregroundStyle(DN.green)
            GoldButton(title: "Done") { dismiss() }
        }
        .padding(28)
        .presentationDetents([.medium])
        .onAppear { pop = true }
    }
}
