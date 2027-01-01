import SwiftUI

struct BranchBar: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        Menu {
            ForEach(Branch.all) { branch in
                Button {
                    store.branch = branch
                } label: {
                    Label(branch.name, systemImage: store.branch.id == branch.id ? "checkmark.circle.fill" : "storefront")
                }
            }
        } label: {
            HStack(spacing: 8) {
                TinyIcon(system: "storefront.fill", tint: DN.green)
                VStack(alignment: .leading, spacing: 1) {
                    Text(store.branch.name).font(.subheadline.bold()).foregroundStyle(DN.ink)
                    Text("Pickup only · \(store.branch.address)")
                        .font(.caption2).foregroundStyle(DN.muted).lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.down").font(.caption.bold()).foregroundStyle(DN.gold)
            }
            .padding(12)
            .dnCard()
        }
    }
}

struct HeroCard: View {
    @State private var float = false
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [DN.green, DN.deepGreen, Color(red: 0.35, green: 0.16, blue: 0.05)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(DN.gold.opacity(0.25)).frame(width: 190).offset(x: 210, y: -70)
            Text("🍛").font(.system(size: 104))
                .rotation3DEffect(.degrees(float ? 14 : -14), axis: (x: 0.4, y: 1, z: 0), perspective: 0.6)
                .offset(x: 225, y: float ? -14 : 4)
                .shadow(color: .black.opacity(0.4), radius: 16, y: 12)
                .animation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true), value: float)
            VStack(alignment: .leading, spacing: 6) {
                Text("Order ahead,\npick up fresh")
                    .font(.system(size: 28, weight: .black, design: .rounded)).foregroundStyle(.white)
                Text("No queue. Hot from the tandoor.")
                    .font(.subheadline).foregroundStyle(DN.gold)
            }
            .padding(18)
        }
        .frame(height: 178)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(DN.gold.opacity(0.55), lineWidth: 1))
        .onAppear { float = true }
    }
}

struct DishCard: View {
    @EnvironmentObject var store: AppStore
    let item: MenuItem
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(LinearGradient(colors: [DN.cream, DN.border.opacity(0.65)], startPoint: .top, endPoint: .bottom))
                    .frame(height: 104)
                Text(item.emoji).font(.system(size: 56))
                    .frame(maxWidth: .infinity).frame(height: 104)
                    .shadow(color: DN.green.opacity(0.25), radius: 8, y: 7)
                Button { store.toggleFavourite(item) } label: {
                    Image(systemName: store.favourites.contains(item.id) ? "heart.fill" : "heart")
                        .foregroundStyle(.red)
                        .padding(7).background(.white.opacity(0.92), in: Circle())
                }
                .padding(8)
                if !item.isAvailable {
                    Text("SOLD OUT").font(.caption2.bold()).foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Color.red, in: Capsule())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                        .padding(8)
                }
            }
            Text(item.name).font(.subheadline.bold()).foregroundStyle(DN.ink).lineLimit(1)
            Text(item.detail).font(.caption).foregroundStyle(DN.muted).lineLimit(2)
                .frame(height: 30, alignment: .top)
            HStack {
                Text(aud(item.price)).font(.headline).foregroundStyle(DN.green)
                Spacer()
                StepperControl(item: item)
            }
        }
        .padding(12)
        .dnCard()
        .opacity(item.isAvailable ? 1 : 0.62)
        .tilt3D()
    }
}

struct StepperControl: View {
    @EnvironmentObject var store: AppStore
    let item: MenuItem
    var body: some View {
        let qty = store.quantity(of: item)
        if qty == 0 {
            Button { withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { store.add(item) } } label: {
                Image(systemName: "plus").font(.headline.bold()).foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(DN.green, in: Circle())
                    .overlay(Circle().stroke(DN.gold, lineWidth: 1.5))
                    .shadow(color: DN.green.opacity(0.35), radius: 7, y: 4)
            }
            .disabled(!item.isAvailable)
        } else {
            HStack(spacing: 10) {
                Button { store.setQuantity(item, qty - 1) } label: { Image(systemName: "minus.circle.fill") }
                Text("\(qty)").font(.headline).frame(minWidth: 18)
                Button { store.add(item) } label: { Image(systemName: "plus.circle.fill") }
            }
            .font(.title3).foregroundStyle(DN.green)
        }
    }
}

struct HomeView: View {
    @EnvironmentObject var store: AppStore
    @State private var search = ""
    @State private var category = "All"
    private var shown: [MenuItem] {
        store.menu.filter {
            (category == "All" || $0.category == category) &&
            (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search))
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BranchBar()
                HeroCard()
                if store.usingSampleMenu {
                    Label("Sample menu shown. Add Firebase iOS config to load the live 180-item menu.",
                          systemImage: "info.circle.fill")
                        .font(.caption).foregroundStyle(DN.muted)
                }
                Text("Popular").font(.title3.bold()).foregroundStyle(DN.ink)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(store.menu.filter(\.isPopular)) { item in
                            DishCard(item: item).frame(width: 205)
                        }
                    }.padding(.vertical, 4)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 9) {
                        ForEach(store.categories, id: \.self) { cat in
                            Button { withAnimation { category = cat } } label: {
                                Text(cat).font(.subheadline.bold())
                                    .padding(.horizontal, 15).padding(.vertical, 9)
                                    .foregroundStyle(category == cat ? .white : DN.green)
                                    .background(category == cat ? DN.green : .white, in: Capsule())
                                    .overlay(Capsule().stroke(DN.border, lineWidth: 1))
                            }
                        }
                    }
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    ForEach(shown) { item in DishCard(item: item) }
                }
            }
            .padding(16)
            .padding(.bottom, 86)
        }
        .background(DN.cream)
        .navigationTitle("Delhi Nights")
        .searchable(text: $search, prompt: "Search dishes")
        .task {
            if let live = try? await FirestoreREST.fetchMenu(), !live.isEmpty {
                store.menu = live
                store.usingSampleMenu = false
            }
        }
    }
}
