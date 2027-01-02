import SwiftUI
import GoogleSignIn

@main
struct DelhiNightsApp: App {
    @StateObject private var store = AppStore()
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store)
                .onOpenURL { url in
                    _ = GIDSignIn.sharedInstance.handle(url)
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: AppStore
    @State private var showSplash = true
    var body: some View {
        ZStack {
            // Cream through every safe area, including below the bottom
            // bar - the window's default white must never show as a strip.
            DN.cream.ignoresSafeArea()
            VStack(spacing: 0) {
                Group {
                    switch store.tab {
                    case 0: HomeView(mode: .menu)
                    case 1: OffersView()
                    case 3: VoiceView()
                    case 4: OrdersView()
                    case 5: NavigationStack { MoreView() }
                    default: HomeView(mode: .home)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                DNBottomBar()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DN.cream)
            if showSplash {
                SplashView()
                    .transition(.opacity)
                    .task {
                        try? await Task.sleep(nanoseconds: 2_400_000_000)
                        withAnimation(.easeOut(duration: 0.5)) { showSplash = false }
                    }
            }
        }
        .sheet(isPresented: $store.showCart) {
            NavigationStack { CartView() }.environmentObject(store)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.showProfile) {
            NavigationStack { ProfileView() }.environmentObject(store)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.showFavourites) {
            NavigationStack { FavouritesView() }.environmentObject(store)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.showQR) {
            QRScannerView().environmentObject(store)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .alert("Delhi Nights", isPresented: Binding(
            get: { store.lastMessage != nil },
            set: { if !$0 { store.lastMessage = nil } }
        )) {
            Button("OK", role: .cancel) { store.lastMessage = nil }
        } message: {
            Text(store.lastMessage ?? "")
        }
    }
}

struct ProfileView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    @State private var email = ""
    @State private var password = ""
    @State private var localError = ""
    @State private var busy = false

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(spacing: 16) {
                hero
                if let signedIn = store.signedInEmail {
                    signedInCard(email: signedIn)
                    ProfileHubGrid()
                } else {
                    signInCard
                }
                detailsCard
                rewardsCard
                Text("Pickup only at \(store.branch.name). \(DN.buildMarker).")
                    .font(.caption2).foregroundStyle(DN.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16).padding(.bottom, 28)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.visible)
        .scrollBounceBehavior(.always)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DN.cream)
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [DN.green, DN.deepGreen], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(DN.gold.opacity(0.28)).frame(width: 190, height: 190)
                .offset(x: 235, y: -72)
            HStack(alignment: .center, spacing: 14) {
                Image("DNLogo").resizable().scaledToFit()
                    .frame(width: 72, height: 72)
                    .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(DN.gold, lineWidth: 2))
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.isSignedIn ? "Welcome back" : "Welcome to Delhi Nights")
                        .font(.title3.bold()).foregroundStyle(.white)
                    Text(store.signedInEmail ?? (store.isGuest ? "Browsing as guest" : "Sign in for orders, rewards and faster checkout"))
                        .font(.caption).foregroundStyle(.white.opacity(0.88)).lineLimit(2)
                    Label("\(store.branch.name) · Pickup only", systemImage: "mappin.circle.fill")
                        .font(.caption.bold()).foregroundStyle(DN.gold)
                }
                Spacer(minLength: 0)
            }
            .padding(18)
        }
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: DN.green.opacity(0.25), radius: 14, y: 8)
    }

    private func signedInCard(email: String) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            Label("Signed in", systemImage: "person.crop.circle.fill.badge.checkmark")
                .font(.headline).foregroundStyle(DN.green)
            Text(email).font(.subheadline.bold()).foregroundStyle(DN.ink)
            if !store.signedInName.isEmpty {
                Text(store.signedInName).font(.caption).foregroundStyle(DN.muted)
            }
            Button(role: .destructive) { store.signOut() } label: {
                Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right")
                    .fontWeight(.bold).frame(maxWidth: .infinity).padding(.vertical, 13)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.red.opacity(0.45)))
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).dnCard()
    }

    private var signInCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("Sign in").font(.headline).foregroundStyle(DN.green)
            if !store.firebaseConfigured {
                Label("Firebase setup pending", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption.bold()).foregroundStyle(.orange)
                Text(store.firebaseSetupProblem).font(.caption).foregroundStyle(DN.muted)
            }
            field(icon: "envelope.fill") {
                TextField("Email", text: $email)
                    .keyboardType(.emailAddress).textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            field(icon: "lock.fill") {
                SecureField("Password", text: $password)
            }
            if !localError.isEmpty {
                Text(localError).font(.caption.bold()).foregroundStyle(.red)
            }
            Button { submit(create: false) } label: {
                HStack {
                    if busy { ProgressView().tint(.white) }
                    Text("Sign in with email").fontWeight(.bold)
                }
                .foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 15)
                .background(DN.green, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 15).stroke(DN.gold.opacity(0.8)))
            }
            .disabled(busy)
            Button { submit(create: true) } label: {
                Text("Create account").fontWeight(.bold).foregroundStyle(DN.green)
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .overlay(RoundedRectangle(cornerRadius: 15).stroke(DN.green, lineWidth: 1.4))
            }
            .disabled(busy)

            HStack(spacing: 10) {
                Rectangle().fill(DN.border).frame(height: 1)
                Text("or").font(.caption.bold()).foregroundStyle(DN.muted)
                Rectangle().fill(DN.border).frame(height: 1)
            }

            socialButton(title: "Continue with Google", system: "g.circle.fill",
                         foreground: DN.ink, background: .white, border: DN.border) {
                Task { await store.signInWithGoogle() }
            }
            socialButton(title: "Continue with Facebook", system: "f.circle.fill",
                         foreground: .white, background: Color(red: 0.09, green: 0.47, blue: 0.95),
                         border: Color(red: 0.09, green: 0.47, blue: 0.95)) {
                Task { await store.signInWithFacebook() }
            }
            Text("Facebook code is wired; it needs the Meta App ID + Firebase Facebook provider gate (see README).")
                .font(.caption2).foregroundStyle(DN.muted)
            Button {
                store.continueAsGuest()
                dismiss()
            } label: {
                Label("Continue as guest", systemImage: "person.fill")
                    .fontWeight(.bold).foregroundStyle(DN.green)
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(DN.gold.opacity(0.18), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            }
            Text("Guest can browse and build a cart. Sign in before checkout so the order reaches Admin. Apple sign-in pending.")
                .font(.caption2).foregroundStyle(DN.muted)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).dnCard()
    }

    private func field<Content: View>(icon: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(DN.gold).frame(width: 22)
            content()
        }
        .padding(13)
        .background(DN.cream, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(DN.border))
    }

    private func socialButton(title: String, system: String, foreground: Color,
                              background: Color, border: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: system).fontWeight(.bold)
                .foregroundStyle(foreground)
                .frame(maxWidth: .infinity).padding(.vertical, 14)
                .background(background, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 15).stroke(border))
        }
    }

    private func submit(create: Bool) {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanEmail.contains("@"), cleanEmail.contains(".") else {
            localError = "Enter a valid email address."
            return
        }
        guard password.count >= 6 else {
            localError = "Password must be at least 6 characters."
            return
        }
        localError = ""
        busy = true
        Task {
            if create { await store.createAccount(email: cleanEmail, password: password) }
            else { await store.signIn(email: cleanEmail, password: password) }
            busy = false
        }
    }

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            Label("My details", systemImage: "person.text.rectangle.fill")
                .font(.headline).foregroundStyle(DN.green)
            field(icon: "person.fill") {
                TextField("Your name", text: $store.customerName)
            }
            field(icon: "phone.fill") {
                TextField("Mobile 04xx xxx xxx", text: $store.customerMobile)
                    .keyboardType(.phonePad)
            }
            if let table = store.selectedTable {
                Label("Table \(table) selected from QR", systemImage: "qrcode.viewfinder")
                    .font(.caption.bold()).foregroundStyle(DN.green)
            }
            GoldButton(title: "Save details", system: "checkmark.circle.fill") {
                store.saveProfile()
                store.lastMessage = "Details saved"
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).dnCard()
    }

    private var rewardsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Rewards Wallet", systemImage: "star.fill")
                    .font(.headline).foregroundStyle(DN.green)
                Spacer()
                Text(store.isSignedIn ? "Live" : "Sample account")
                    .font(.caption2.bold()).foregroundStyle(DN.gold)
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(DN.gold.opacity(0.16), in: Capsule())
            }
            HStack(spacing: 14) {
                Text("⭐").font(.system(size: 42))
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(store.rewardPoints) points").font(.title3.bold()).foregroundStyle(DN.ink)
                    Text("\(aud(store.memberMoney)) member money · 200 pts = A$10")
                        .font(.caption).foregroundStyle(DN.muted)
                    ProgressView(value: Double(store.rewardPoints % 200), total: 200).tint(DN.gold)
                    Text("\(200 - (store.rewardPoints % 200)) pts to next A$10")
                        .font(.caption2).foregroundStyle(DN.muted)
                }
            }
            Divider()
            NavigationLink(destination: RewardsWalletPage()) {
                Label("Open Rewards Wallet", systemImage: "wallet.pass.fill")
                    .font(.subheadline.bold()).foregroundStyle(DN.green)
            }
            NavigationLink(destination: GiftCardsPage()) {
                Label("Gift card balance \(aud(store.giftCardBalance))", systemImage: "gift.fill")
                    .font(.subheadline).foregroundStyle(DN.ink)
            }
            if store.isSignedIn {
                NavigationLink(destination: ReferFriendPage()) {
                    Label("Referral: friend 100 pts, you 200 pts", systemImage: "person.2.fill")
                        .font(.subheadline).foregroundStyle(DN.ink)
                }
            }
            NavigationLink(destination: FavouritesView()) {
                Label("\(store.favourites.count) favourite dishes", systemImage: "heart.fill")
                    .font(.subheadline).foregroundStyle(DN.ink)
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).dnCard()
    }
}

struct FavouritesView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 14) {
                let favs = store.menu.filter { store.favourites.contains($0.id) }
                if favs.isEmpty {
                    Text("No favourites yet. Tap the heart on a dish.")
                        .foregroundStyle(DN.muted).padding(.top, 40)
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    ForEach(favs) { item in DishCard(item: item, mode: .pickup) }
                }
            }
            .padding(16).padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.visible)
        .scrollBounceBehavior(.always)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DN.cream)
        .navigationTitle("Favourites")
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }
}
