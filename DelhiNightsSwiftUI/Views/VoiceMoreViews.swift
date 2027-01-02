import SwiftUI
import Speech
import AVFoundation

/// Rule-based voice ordering, same approach as Flutter (no AI key, no cost).
/// Say e.g. "add butter chicken" or "reorder my last order".
@MainActor
final class VoiceAssistant: ObservableObject {
    @Published var transcript = ""
    @Published var reply = "Tap the mic and say: add butter chicken"
    @Published var listening = false
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-AU"))
    private var task: SFSpeechRecognitionTask?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private let engine = AVAudioEngine()

    func toggle(store: AppStore) {
        if listening { stop(); handle(store: store) } else { start() }
    }

    private func start() {
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            guard status == .authorized else {
                Task { @MainActor in self?.reply = "Speech permission needed in Settings." }
                return
            }
            Task { @MainActor in self?.begin() }
        }
    }

    private func begin() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            self.request = request
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }
            engine.prepare()
            try engine.start()
            listening = true
            reply = "Listening, speak now"
            task = recognizer?.recognitionTask(with: request) { [weak self] result, _ in
                guard let self else { return }
                Task { @MainActor in
                    if let result { self.transcript = result.bestTranscription.formattedString }
                }
            }
        } catch {
            reply = "Microphone could not start."
        }
    }

    private func stop() {
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        listening = false
    }

    func handle(store: AppStore) {
        let text = transcript.lowercased()
        if text.contains("checkout") || text.contains("pay") {
            if store.cartCount > 0 { store.showCart = true; reply = "Opening your cart to checkout." }
            else { reply = "Your cart is empty. Say: add butter chicken." }
            return
        }
        if text.contains("reserve") || text.contains("book a table") {
            store.tab = 2; reply = "Opening Reserve. Choose date, guests and table."
            return
        }
        if text.contains("offer") || text.contains("promo") {
            store.tab = 1; reply = "Here are today's offers and promo codes."
            return
        }
        if text.contains("favourite") || text.contains("favorite") {
            store.showFavourites = true; reply = "Here are your favourite dishes."
            return
        }
        if text.contains("open") && (text.contains("when") || text.contains("time") || text.contains("close")) {
            reply = store.storeSettings.statusText
            return
        }
        if text.contains("remove") || text.contains("delete") {
            if let line = store.cart.first(where: { text.contains($0.item.name.lowercased()) }) {
                store.setQuantity(line.item, 0, mode: .pickup)
                reply = "Removed \(line.item.name) from your cart."
            } else { reply = "That dish is not in your cart." }
            return
        }
        if text.contains("reorder") || text.contains("last order") {
            if let last = store.orders.first {
                store.reorder(last)
                reply = "Added your last order to the pickup bag."
            } else {
                reply = "No previous order found yet."
            }
            return
        }
        if let item = store.menu.first(where: { text.contains($0.name.lowercased()) }) {
            let words = ["one":1,"two":2,"three":3,"four":4,"five":5,"six":6]
            let qty = words.first(where: { text.contains($0.key) })?.value
                ?? text.split(separator: " ").compactMap { Int($0) }.first ?? 1
            store.setQuantity(item, store.quantity(of: item, mode: .pickup) + qty, mode: .pickup)
            reply = "Added \(qty) × \(item.name). Say checkout when ready."
            return
        }
        reply = "I heard: \(transcript). Try: add butter chicken."
    }
}

struct VoiceView: View {
    @EnvironmentObject var store: AppStore
    @StateObject private var voice = VoiceAssistant()
    @State private var pulse = false
    var body: some View {
        VStack(spacing: 0) {
            DNHeader(title: "Voice")
            ScrollView(.vertical, showsIndicators: true) {
            VStack(spacing: 24) {
            Spacer(minLength: 24)
            ZStack {
                Circle().stroke(DN.gold.opacity(0.5), lineWidth: 3)
                    .frame(width: pulse ? 230 : 190)
                    .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: pulse)
                Button { voice.toggle(store: store) } label: {
                    Image(systemName: voice.listening ? "stop.fill" : "mic.fill")
                        .font(.system(size: 54, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 150, height: 150)
                        .background(LinearGradient(colors: voice.listening ? [.red, .orange] : [DN.gold, .orange],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing), in: Circle())
                        .shadow(color: DN.gold.opacity(0.55), radius: 22, y: 14)
                }
            }
            Text(voice.listening ? "Listening, speak now" : "Voice ordering")
                .font(.title3.bold()).foregroundStyle(voice.listening ? .red : DN.ink)
            if !voice.transcript.isEmpty {
                Text(voice.transcript).font(.headline).foregroundStyle(DN.green)
                    .multilineTextAlignment(.center).padding(.horizontal)
            }
            Text(voice.reply).foregroundStyle(DN.muted).multilineTextAlignment(.center).padding(.horizontal)
            VStack(alignment: .leading, spacing: 8) {
                Text("Try saying").font(.headline).foregroundStyle(DN.green)
                ForEach(["Add two butter chicken", "Reorder my last order", "Remove garlic naan",
                         "Book a table", "Show offers", "When do you close?", "Checkout"], id: \.self) { phrase in
                    Button {
                        voice.transcript = phrase
                        voice.handle(store: store)
                    } label: {
                        Label(phrase, systemImage: "mic.fill")
                            .font(.subheadline).foregroundStyle(DN.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12).background(.white, in: RoundedRectangle(cornerRadius: 13))
                            .overlay(RoundedRectangle(cornerRadius: 13).stroke(DN.border))
                    }
                }
                if store.cartCount > 0 {
                    Text("Cart: \(store.cartCount) items · \(aud(store.total))")
                        .font(.subheadline.bold()).foregroundStyle(DN.green)
                }
            }
            .padding(.horizontal)
            Spacer(minLength: 24)
            }
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.visible)
            .scrollBounceBehavior(.always)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(DN.cream)
        .onAppear { pulse = true }
    }
}

/// Flutter More tab: big cards Payment Details / My Orders /
/// Notifications / Inbox / About Us, then rewards + account rows.
struct MoreView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        VStack(spacing: 0) {
            DNHeader(title: "More")
            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 13) {
                    navCard("Payment Details", "Saved cards, gift cards and payment options", "creditcard.fill", .yellow) { PaymentDetailsPage() }
                    navCard("My Orders", "Pickup orders and table reservations", "bag.fill", .pink) { OrderHistoryPage() }
                    navCard("Notifications", store.notifications.isEmpty ? "Order updates, offers and rewards" : "\(store.unreadNotifications) unread · \(store.notifications.count) updates", "bell.fill", .yellow) { NotificationsPage() }
                    navCard("Inbox", "Messages from Delhi Nights", "envelope.fill", .blue) { NotificationsPage() }
                    navCard("Track Order", store.activeOrder.map { "Order #\($0.id) · \($0.status.label)" } ?? "Live pickup status", "location.circle.fill", .green) { TrackOrderPage() }
                    navCard("Settings", "Notifications, privacy and account", "gearshape.fill", .gray) { SettingsPage() }
                    card("About Us", "Delhi Nights story and store details", "info.circle.fill", .blue) {
                        store.lastMessage = "Delhi Nights - \(store.branch.name)\n\(store.branch.address)\n\(store.storeSettings.statusText)\nPickup only."
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Label("Rewards Wallet", systemImage: "star.fill")
                            .font(.headline).foregroundStyle(DN.green)
                        HStack(spacing: 13) {
                            Text("⭐").font(.system(size: 38))
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(store.rewardPoints) points").font(.headline)
                                Text("\(aud(store.memberMoney)) member money · 200 pts = A$10\(store.isSignedIn ? "" : " (sample account)")")
                                    .font(.caption).foregroundStyle(DN.muted)
                                ProgressView(value: Double(store.rewardPoints % 200), total: 200).tint(DN.gold)
                            }
                        }
                        Divider()
                        NavigationLink(destination: RewardsWalletPage()) {
                            row("Rewards Wallet", "star.fill", .orange, "\(store.rewardPoints) points · history and barcode")
                        }
                        NavigationLink(destination: PromoCodesPage()) {
                            row("Promo Codes", "tag.fill", .orange, "Available and used codes")
                        }
                        NavigationLink(destination: GiftCardsPage()) {
                            row("Gift Cards", "gift.fill", .pink, "Balance \(aud(store.giftCardBalance)) · add or buy")
                        }
                        NavigationLink(destination: ReferFriendPage()) {
                            row("Refer a Friend", "person.2.fill", .purple, "Friend 100 pts, you 200 pts")
                        }
                        Button {
                            store.lastMessage = "Cobblebank 4.2 from 582 Google reviews. Rate your order after checkout."
                        } label: { row("Reviews", "star.fill", .orange, "Cobblebank 4.2 from 582 Google reviews") }
                        Button { store.showFavourites = true } label: {
                            row("Favourites", "heart.fill", .red, "\(store.favourites.count) saved dishes")
                        }
                        Button { store.showProfile = true } label: {
                            row("Profile", "person.crop.circle.fill", DN.green, "Name, mobile and sign-in")
                        }
                    }
                    .padding(15).dnCard()

                    Text(store.firebaseConfigured ? "Firebase delhinightsapps connected. Pickup only. Stripe test payments live via payment server. Apple sign-in and FCM pending." : "Firebase setup pending: add real GoogleService-Info.plist. Pickup only.")
                        .font(.caption2).foregroundStyle(DN.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(14).padding(.bottom, 24)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.visible)
            .scrollBounceBehavior(.always)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(red: 0.99, green: 0.96, blue: 0.94))
        }
    }
    private func navCard<Destination: View>(_ title: String, _ detail: String, _ system: String, _ tint: Color,
                                            @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink(destination: destination()) {
            HStack(spacing: 15) {
                Image(systemName: system).font(.title3).foregroundStyle(tint)
                    .frame(width: 58, height: 58)
                    .background(DN.green, in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline).foregroundStyle(DN.ink)
                    Text(detail).font(.caption).foregroundStyle(DN.muted).lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(DN.orange)
            }
            .padding(15)
            .background(.white, in: RoundedRectangle(cornerRadius: 21, style: .continuous))
            .shadow(color: .black.opacity(0.05), radius: 9, y: 5)
        }
        .buttonStyle(.plain)
    }
    private func card(_ title: String, _ detail: String, _ system: String, _ tint: Color,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 15) {
                Image(systemName: system).font(.title3).foregroundStyle(tint)
                    .frame(width: 58, height: 58)
                    .background(DN.green, in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline).foregroundStyle(DN.ink)
                    Text(detail).font(.caption).foregroundStyle(DN.muted).lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(DN.orange)
            }
            .padding(15)
            .background(.white, in: RoundedRectangle(cornerRadius: 21, style: .continuous))
            .shadow(color: .black.opacity(0.05), radius: 9, y: 5)
        }
    }
    private func row(_ title: String, _ icon: String, _ tint: Color, _ detail: String) -> some View {
        HStack(spacing: 12) {
            TinyIcon(system: icon, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.bold())
                Text(detail).font(.caption).foregroundStyle(DN.muted)
            }
            Spacer()
        }
    }
}
