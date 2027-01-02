import SwiftUI

@main
struct DelhiNightsApp: App {
    @StateObject private var store = AppStore()
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: AppStore
    @State private var showSplash = true
    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                Group {
                    switch store.tab {
                    case 0: HomeView(mode: .menu)
                    case 1: OffersView()
                    case 3: VoiceView()
                    case 4: OrdersView()
                    case 5: MoreView()
                    default: HomeView(mode: .home)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                DNBottomBar()
            }
            if showSplash {
                SplashView()
                    .transition(.opacity)
                    .onTapGesture { withAnimation { showSplash = false } }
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
            QRInfoView().environmentObject(store)
                .presentationDetents([.medium, .large])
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

struct QRInfoView: View {
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "qrcode.viewfinder").font(.system(size: 72)).foregroundStyle(DN.green)
            Text("Table QR").font(.title3.bold())
            Text("Scan the QR code on your table to start a table order. Camera scanner wiring is pending - Reserve tab works meanwhile.")
                .font(.subheadline).foregroundStyle(DN.muted).multilineTextAlignment(.center)
            GoldButton(title: "Done") { dismiss() }
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct ProfileView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    @State private var email = ""
    @State private var password = ""
    var body: some View {
        List {
            Section("My details") {
                TextField("Your name", text: $store.customerName)
                TextField("Mobile 04xx xxx xxx", text: $store.customerMobile).keyboardType(.phonePad)
                Button("Save details") { store.saveProfile(); store.lastMessage = "Details saved" }
            }
            Section("Sign in") {
                if !store.firebaseConfigured {
                    Label("Firebase setup pending", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text(store.firebaseSetupProblem)
                        .font(.caption).foregroundStyle(DN.muted)
                    Text("Firebase Console delhinightsapps -> Add app -> iOS -> bundle com.delhinights.restaurantapp -> download GoogleService-Info.plist -> replace the placeholder in Xcode. Steps in README.")
                        .font(.caption).foregroundStyle(DN.muted)
                } else if let signedIn = store.signedInEmail {
                    Label(signedIn, systemImage: "person.crop.circle.fill.badge.checkmark")
                    Button("Sign out", role: .destructive) { store.signOut() }
                } else {
                    TextField("Email", text: $email)
                        .keyboardType(.emailAddress).textInputAutocapitalization(.never)
                    SecureField("Password", text: $password)
                    Button("Sign in with email") {
                        Task { await store.signIn(email: email, password: password) }
                    }
                    Button("Create account") {
                        Task { await store.createAccount(email: email, password: password) }
                    }
                    Button {
                        Task { await store.signInWithGoogle() }
                    } label: {
                        Label("Continue with Google", systemImage: "g.circle.fill")
                    }
                    Text("Apple sign-in pending (needs Apple Developer + Firebase Apple provider).")
                        .font(.caption).foregroundStyle(DN.muted)
                }
            }
            Section("Rewards") {
                Text("\(store.rewardPoints) points · \(aud(store.memberMoney)) member money\(store.isSignedIn ? "" : " (sample account)")")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("Profile")
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }
}

struct FavouritesView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                let favs = store.menu.filter { store.favourites.contains($0.id) }
                if favs.isEmpty {
                    Text("No favourites yet. Tap the heart on a dish.")
                        .foregroundStyle(DN.muted).padding(.top, 40)
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    ForEach(favs) { item in DishCard(item: item) }
                }
            }
            .padding(16).padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.visible)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DN.cream)
        .navigationTitle("Favourites")
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }
}
