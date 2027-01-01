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
        }
        .sheet(isPresented: $store.showProfile) {
            NavigationStack { ProfileView() }.environmentObject(store)
        }
        .sheet(isPresented: $store.showFavourites) {
            NavigationStack { FavouritesView() }.environmentObject(store)
        }
        .sheet(isPresented: $store.showQR) {
            QRInfoView().environmentObject(store)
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
        .presentationDetents([.medium])
    }
}

struct ProfileView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    var body: some View {
        List {
            Section("My details") {
                TextField("Your name", text: $store.customerName)
                TextField("Mobile 04xx xxx xxx", text: $store.customerMobile).keyboardType(.phonePad)
                Button("Save details") { store.saveProfile(); store.lastMessage = "Details saved" }
            }
            Section("Sign in") {
                Label("Google / Apple / email sign-in - setup pending", systemImage: "person.crop.circle.badge.clock")
                    .foregroundStyle(DN.muted)
                Text("Live sign-in needs Firebase Auth wiring. Cart, favourites and rewards work on this device meanwhile.")
                    .font(.caption).foregroundStyle(DN.muted)
            }
            Section("Rewards") {
                Text("\(store.rewardPoints) points · \(aud(store.memberMoney)) member money (sample account)")
            }
        }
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
            .padding(16)
        }
        .background(DN.cream)
        .navigationTitle("Favourites")
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }
}
