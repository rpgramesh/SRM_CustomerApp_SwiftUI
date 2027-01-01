import SwiftUI

struct ReserveView: View {
    @EnvironmentObject var store: AppStore
    @State private var date = Date().addingTimeInterval(24 * 3600)
    @State private var guests = 2
    @State private var duration = 1.5
    @State private var payment = "Pay at Counter"
    @State private var confirmed = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BranchBar()
                ZStack(alignment: .bottomLeading) {
                    LinearGradient(colors: [DN.green, Color(red: 0.3, green: 0.18, blue: 0.05)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Text("🍽️").font(.system(size: 86)).offset(x: 240, y: -18)
                        .shadow(color: .black.opacity(0.4), radius: 14, y: 10)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Reserve a table").font(.title.bold()).foregroundStyle(.white)
                        Text("Pre-order food, ready on arrival.").foregroundStyle(DN.gold)
                    }.padding(18)
                }
                .frame(height: 150)
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .tilt3D()

                VStack(spacing: 14) {
                    DatePicker("Date and time", selection: $date, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                    Stepper("Guests: \(guests)", value: $guests, in: 1...8)
                    Picker("Duration", selection: $duration) {
                        Text("1 hour").tag(1.0)
                        Text("1.5 hours").tag(1.5)
                        Text("2 hours").tag(2.0)
                    }.pickerStyle(.segmented)
                    Picker("Payment", selection: $payment) {
                        Text("Pay at Counter").tag("Pay at Counter")
                        Text("Pay Now (test)").tag("Pay Now")
                    }.pickerStyle(.segmented)
                }
                .padding(16).dnCard()

                Text("Table choice, opening-hours slots, table locks and pre-order items come from the same Firestore tables as Flutter. That wiring is pending - this screen captures the booking details only.")
                    .font(.caption).foregroundStyle(DN.muted)

                GoldButton(title: "Reserve Table", system: "calendar.badge.checkmark") {
                    confirmed = true
                }
            }
            .padding(16).padding(.bottom, 86)
        }
        .background(DN.cream)
        .navigationTitle("Reserve")
        .alert("Reservation details saved (trial)", isPresented: $confirmed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("\(guests) guests at \(store.branch.name), \(date.formatted(date: .abbreviated, time: .shortened)), \(payment). Live table booking wiring pending.")
        }
    }
}

struct OffersView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Special deals").font(.title3.bold())
                ForEach(SampleData.deals) { deal in
                    HStack(spacing: 14) {
                        Text(deal.emoji).font(.system(size: 46))
                            .frame(width: 76, height: 76)
                            .background(LinearGradient(colors: [DN.gold.opacity(0.35), DN.cream], startPoint: .top, endPoint: .bottom),
                                        in: RoundedRectangle(cornerRadius: 18))
                            .shadow(color: DN.gold.opacity(0.4), radius: 9, y: 6)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(deal.kind.uppercased()).font(.caption2.bold()).foregroundStyle(DN.gold)
                            Text(deal.title).font(.headline).lineLimit(2)
                            Text(deal.detail).font(.caption).foregroundStyle(DN.muted).lineLimit(2)
                            Text(aud(deal.price)).font(.headline).foregroundStyle(DN.green)
                        }
                        Spacer()
                    }
                    .padding(14).dnCard().tilt3D()
                }
                Text("Sample deals - live special_deals need the Firestore rules publish, same as Flutter.")
                    .font(.caption).foregroundStyle(DN.muted)
                Text("Promo codes").font(.title3.bold())
                HStack(spacing: 12) {
                    TinyIcon(system: "ticket.fill", tint: .orange)
                    VStack(alignment: .leading) {
                        Text("WELCOME10").font(.headline)
                        Text("10% off pickup orders A$30+ (sample check)").font(.caption).foregroundStyle(DN.muted)
                    }
                    Spacer()
                }
                .padding(14).dnCard()
            }
            .padding(16).padding(.bottom, 86)
        }
        .background(DN.cream)
        .navigationTitle("Offers")
    }
}

struct OrdersView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if store.orders.isEmpty {
                    VStack(spacing: 12) {
                        Text("🧾").font(.system(size: 60))
                        Text("No orders yet").font(.headline)
                        Text("Your pickup orders and reorder will show here.").foregroundStyle(DN.muted)
                    }.frame(maxWidth: .infinity).padding(.vertical, 60)
                }
                ForEach(store.orders) { order in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(order.id).font(.headline)
                                Text("Pickup \(order.pickupTime.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption).foregroundStyle(DN.muted)
                            }
                            Spacer()
                            Text(aud(order.total)).font(.headline).foregroundStyle(DN.green)
                        }
                        StatusTimeline(status: order.status)
                        ForEach(order.items, id: \.name) { line in
                            HStack {
                                Text("\(line.quantity) × \(line.name)").font(.subheadline)
                                Spacer()
                                Text(aud(line.price * Double(line.quantity))).font(.subheadline)
                            }
                        }
                        Button {
                            store.reorder(order)
                        } label: {
                            Label("Reorder", systemImage: "arrow.counterclockwise.circle.fill")
                                .font(.subheadline.bold()).foregroundStyle(DN.green)
                        }
                    }
                    .padding(16).dnCard()
                }
            }
            .padding(16).padding(.bottom, 86)
        }
        .background(DN.cream)
        .navigationTitle("My Orders")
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
