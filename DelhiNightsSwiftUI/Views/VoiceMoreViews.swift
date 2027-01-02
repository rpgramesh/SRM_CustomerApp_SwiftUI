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
            store.add(item)
            reply = "Added \(item.name). Say checkout when ready."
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
            ScrollView {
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
            Spacer(minLength: 24)
            }
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.visible)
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
            ScrollView {
                VStack(spacing: 13) {
                    card("Payment Details", "Cards, gift cards and payment options", "creditcard.fill", .yellow) {
                        store.showCart = true
                    }
                    card("My Orders", "Pickup orders and table reservations", "bag.fill", .pink) {
                        store.tab = 4
                    }
                    card("Notifications", "Order updates, offers and rewards", "bell.fill", .yellow) {
                        store.lastMessage = "Notifications: order and offer updates (push wiring pending)"
                    }
                    card("Inbox", "Messages from Delhi Nights", "envelope.fill", .blue) {
                        store.lastMessage = "Inbox: messages from Delhi Nights (wiring pending)"
                    }
                    card("About Us", "Delhi Nights story and store details", "info.circle.fill", .blue) {
                        store.lastMessage = "Delhi Nights - \(store.branch.name), \(store.branch.address)"
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Label("Rewards Wallet", systemImage: "star.fill")
                            .font(.headline).foregroundStyle(DN.green)
                        HStack(spacing: 13) {
                            Text("⭐").font(.system(size: 38))
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(store.rewardPoints) points").font(.headline)
                                Text("\(aud(store.memberMoney)) member money · 200 pts = A$10 (sample account)")
                                    .font(.caption).foregroundStyle(DN.muted)
                                ProgressView(value: Double(store.rewardPoints % 200), total: 200).tint(DN.gold)
                            }
                        }
                        Divider()
                        row("Gift Cards", "gift.fill", .pink, "Balance \(aud(store.giftCardBalance)) · buy/claim Stripe test wiring pending")
                        row("Refer a Friend", "person.2.fill", .purple, "Friend 100 pts, you 200 pts")
                        row("Reviews", "star.fill", .orange, "Cobblebank 4.2 from 582 Google reviews")
                        row("Favourites", "heart.fill", .red, "\(store.favourites.count) saved dishes")
                        row("Profile", "person.crop.circle.fill", DN.green, "Name, mobile and sign-in")
                    }
                    .padding(15).dnCard()
                    .onTapGesture { store.showProfile = true }

                    Text(store.firebaseConfigured ? "Firebase delhinightsapps connected. Pickup only. Stripe native, Apple sign-in and FCM pending." : "Firebase setup pending: add real GoogleService-Info.plist. Pickup only.")
                        .font(.caption2).foregroundStyle(DN.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(14).padding(.bottom, 24)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.visible)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(red: 0.99, green: 0.96, blue: 0.94))
        }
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
