import SwiftUI
import StripePaymentSheet

/// Drives one Stripe PaymentSheet presentation for a view.
/// Completion only hands the verified-later sheet data back to the
/// view; the view must call StripeService.verifyPaid before writing
/// anything as paid.
@MainActor
final class StripeCheckout: ObservableObject {
    @Published var sheet: PaymentSheet?
    @Published var isPresented = false
    @Published var busy = false
    var onCompleted: ((StripeSheetData) -> Void)?
    var onSetupCompleted: (() -> Void)?
    var onMessage: ((String) -> Void)?
    private var data: StripeSheetData?
    private var isSetup = false

    func pay(amountCents: Int,
             orderId: String? = nil,
             reservationId: String? = nil,
             giftCardCode: String? = nil,
             branchId: String,
             email: String,
             name: String) async {
        busy = true
        defer { busy = false }
        do {
            let (sheet, data) = try await StripeService.shared.makePaymentSheet(
                amountCents: amountCents, orderId: orderId,
                reservationId: reservationId, giftCardCode: giftCardCode,
                branchId: branchId, email: email, name: name)
            self.data = data
            self.isSetup = false
            self.sheet = sheet
            self.isPresented = true
        } catch {
            onMessage?(error.localizedDescription)
        }
    }

    func addCard() async {
        busy = true
        defer { busy = false }
        do {
            sheet = try await StripeService.shared.makeSetupSheet()
            data = nil
            isSetup = true
            isPresented = true
        } catch {
            onMessage?(error.localizedDescription)
        }
    }

    func handle(_ result: PaymentSheetResult) {
        switch result {
        case .completed:
            if isSetup {
                onSetupCompleted?()
            } else if let data {
                onCompleted?(data)
            }
        case .canceled:
            onMessage?("Payment cancelled. Nothing was charged and your cart is kept.")
        case .failed(let error):
            onMessage?("Payment failed: \(error.localizedDescription) Nothing was charged.")
        }
    }
}

extension View {
    /// Attach the Stripe PaymentSheet for a StripeCheckout driver.
    func stripeSheet(_ checkout: StripeCheckout) -> some View {
        background(
            Group {
                if let sheet = checkout.sheet {
                    EmptyView()
                        .paymentSheet(isPresented: Binding(
                            get: { checkout.isPresented },
                            set: { checkout.isPresented = $0 }),
                                      paymentSheet: sheet,
                                      onCompletion: checkout.handle)
                }
            }
        )
    }
}

/// More > Payment Details: saved cards on the payment server
/// (Stripe test mode), add / default / delete, gift-card balance.
struct PaymentDetailsPage: View {
    @EnvironmentObject var store: AppStore
    @StateObject private var checkout = StripeCheckout()
    @State private var cards: [SavedCardRecord] = []
    @State private var loading = false
    @State private var note = ""

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 14) {
                if !store.isSignedIn {
                    VStack(spacing: 12) {
                        Image(systemName: "creditcard.fill")
                            .font(.system(size: 42)).foregroundStyle(DN.gold)
                        Text("Sign in to see and save cards for faster checkout.")
                            .font(.subheadline).foregroundStyle(DN.muted)
                            .multilineTextAlignment(.center)
                        GoldButton(title: "Sign in", system: "person.fill") {
                            store.showProfile = true
                        }
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 40)
                } else {
                    VStack(alignment: .leading, spacing: 11) {
                        Label("Saved cards", systemImage: "creditcard.fill")
                            .font(.headline).foregroundStyle(DN.green)
                        Text("Stripe test mode - test cards only, no live money. Saved cards also appear inside the payment sheet at checkout.")
                            .font(.caption).foregroundStyle(DN.muted)
                        if loading {
                            ProgressView().frame(maxWidth: .infinity)
                        } else if cards.isEmpty {
                            Text("No saved cards yet. Add one below, or tick save card during checkout.")
                                .font(.subheadline).foregroundStyle(DN.muted)
                        } else {
                            ForEach(cards) { card in
                                HStack(spacing: 11) {
                                    Image(systemName: "creditcard.fill")
                                        .foregroundStyle(DN.green)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(card.label).font(.subheadline.bold())
                                        Text("Expires \(card.expMonth)/\(card.expYear)")
                                            .font(.caption).foregroundStyle(DN.muted)
                                    }
                                    Spacer()
                                    if !card.isDefault {
                                        Button("Default") {
                                            Task { await setDefault(card) }
                                        }
                                        .font(.caption.bold()).foregroundStyle(DN.green)
                                    }
                                    Button(role: .destructive) {
                                        Task { await delete(card) }
                                    } label: {
                                        Image(systemName: "trash").foregroundStyle(.red)
                                    }
                                }
                                .padding(13)
                                .background(DN.cream, in: RoundedRectangle(cornerRadius: 13))
                            }
                        }
                        if !note.isEmpty {
                            Text(note).font(.caption).foregroundStyle(DN.muted)
                        }
                        GoldButton(title: checkout.busy ? "Opening Stripe..." : "Add card (Stripe test)",
                                   system: "plus.circle.fill") {
                            checkout.onMessage = { note = $0 }
                            checkout.onSetupCompleted = {
                                note = "Card saved."
                                Task { await load() }
                            }
                            Task { await checkout.addCard() }
                        }
                    }
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading).dnCard()

                    NavigationLink(destination: GiftCardsPage()) {
                        HStack(spacing: 11) {
                            Image(systemName: "gift.fill").foregroundStyle(.pink)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Gift Cards").font(.subheadline.bold()).foregroundStyle(DN.ink)
                                Text("Balance \(aud(store.giftCardBalance)) · add or buy")
                                    .font(.caption).foregroundStyle(DN.muted)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(DN.muted)
                        }
                        .padding(16).dnCard()
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16).padding(.bottom, 28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.visible)
        .scrollBounceBehavior(.always)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DN.cream)
        .navigationTitle("Payment Details")
        .navigationBarTitleDisplayMode(.inline)
        .stripeSheet(checkout)
        .task { await load() }
    }

    private func load() async {
        guard store.isSignedIn else { return }
        loading = true
        defer { loading = false }
        do {
            cards = try await StripeService.shared.savedCards()
        } catch {
            note = error.localizedDescription
        }
    }

    private func setDefault(_ card: SavedCardRecord) async {
        do {
            try await StripeService.shared.setDefaultCard(card.id)
            await load()
        } catch {
            note = error.localizedDescription
        }
    }

    private func delete(_ card: SavedCardRecord) async {
        do {
            try await StripeService.shared.deleteCard(card.id)
            await load()
        } catch {
            note = error.localizedDescription
        }
    }
}
