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
    @State private var tab = 0
    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $tab) {
                NavigationStack { HomeView() }
                    .tabItem { Label("Menu", systemImage: "fork.knife") }.tag(0)
                NavigationStack { OffersView() }
                    .tabItem { Label("Offers", systemImage: "ticket.fill") }.tag(1)
                NavigationStack { ReserveView() }
                    .tabItem { Label("Reserve", systemImage: "calendar.badge.checkmark") }.tag(2)
                NavigationStack { VoiceView() }
                    .tabItem { Label("Voice", systemImage: "mic.fill") }.tag(3)
                NavigationStack { OrdersView() }
                    .tabItem { Label("Reorder", systemImage: "arrow.counterclockwise.circle.fill") }.tag(4)
                NavigationStack { MoreView() }
                    .tabItem { Label("More", systemImage: "ellipsis.circle.fill") }.tag(5)
            }
            .tint(DN.green)

            if store.cartCount > 0 && tab != 3 {
                NavigationStack {
                    NavigationLink { CartView() } label: {
                        HStack {
                            Image(systemName: "bag.fill")
                            Text("\(store.cartCount) items · View Pickup Bag")
                            Spacer()
                            Text(aud(store.total)).fontWeight(.black)
                        }
                        .font(.subheadline.bold()).foregroundStyle(.white)
                        .padding(.horizontal, 18).padding(.vertical, 15)
                        .background(LinearGradient(colors: [DN.green, DN.deepGreen], startPoint: .leading, endPoint: .trailing),
                                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18).stroke(DN.gold.opacity(0.7)))
                        .shadow(color: DN.green.opacity(0.4), radius: 14, y: 8)
                    }
#if os(iOS)
                    .toolbar(.hidden, for: .navigationBar)
#endif
                }
                .frame(height: 56)
                .padding(.horizontal, 16)
                .padding(.bottom, 58)
                .transition(.move(edge: .bottom).combined(with: .opacity))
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
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: store.cartCount)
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
