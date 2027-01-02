import SwiftUI

enum HomeMode { case home, menu }

struct DishCard: View {
    @EnvironmentObject var store: AppStore
    let item: MenuItem
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ZStack(alignment: .topTrailing) {
                DishImage(item: item, height: 108)
                Button { store.toggleFavourite(item) } label: {
                    Image(systemName: store.favourites.contains(item.id) ? "heart.fill" : "heart")
                        .foregroundStyle(store.favourites.contains(item.id) ? .red : DN.muted)
                        .padding(7).background(.white.opacity(0.94), in: Circle())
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
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    VegDot(vegetarian: item.isVegetarian)
                    Text(item.name).font(.subheadline.bold()).foregroundStyle(DN.ink).lineLimit(1)
                }
                Text(item.detail).font(.caption).foregroundStyle(DN.muted).lineLimit(1)
                HStack {
                    Text(aud(item.price)).font(.subheadline.bold()).foregroundStyle(DN.ink)
                    Spacer()
                    StepperControl(item: item)
                }
            }
            .padding(.horizontal, 11).padding(.bottom, 11)
        }
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(DN.border, lineWidth: 1))
        .shadow(color: DN.green.opacity(0.08), radius: 9, y: 5)
        .opacity(item.isAvailable ? 1 : 0.62)
        .tilt3D()
    }
}

/// Flutter stepper: green + circle, then dark-green pill "- qty +".
struct StepperControl: View {
    @EnvironmentObject var store: AppStore
    let item: MenuItem
    var body: some View {
        let qty = store.quantity(of: item)
        if qty == 0 {
            Button { withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { store.add(item) } } label: {
                Image(systemName: "plus").font(.headline.bold()).foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(DN.green, in: Circle())
                    .shadow(color: DN.green.opacity(0.35), radius: 7, y: 4)
            }
            .disabled(!item.isAvailable)
        } else {
            HStack(spacing: 12) {
                Button { store.setQuantity(item, qty - 1) } label: { Image(systemName: "minus") }
                Text("\(qty)").font(.subheadline.bold()).frame(minWidth: 16)
                Button { store.add(item) } label: { Image(systemName: "plus") }
            }
            .font(.subheadline.bold()).foregroundStyle(.white)
            .padding(.horizontal, 13).padding(.vertical, 9)
            .background(DN.green, in: Capsule())
        }
    }
}

struct CategoryTile: View {
    let name: String
    let selected: Bool
    let action: () -> Void
    private var emoji: String {
        switch name {
        case "All": return "🍽️"
        case "Sweets": return "🍰"
        case "Tiffin Curries": return "🍛"
        case "Tiffin Packs": return "🍱"
        case "Jumbo Packs": return "🥘"
        case "Bulk Packs": return "📦"
        case "Snacks": return "🥨"
        default: return "🍴"
        }
    }
    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Text(emoji).font(.system(size: 27))
                Text(name).font(.caption2.bold()).lineLimit(1)
            }
            .foregroundStyle(selected ? .white : DN.ink)
            .frame(width: 76, height: 72)
            .background(selected ? DN.green : .white,
                        in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(selected ? DN.gold : DN.border, lineWidth: selected ? 1.5 : 1))
        }
    }
}

struct HomeView: View {
    @EnvironmentObject var store: AppStore
    let mode: HomeMode
    @State private var category = "All"
    @State private var segment = "Menu"   // Menu / Reserve / Pickup / Offers

    private var searched: [MenuItem] {
        store.menu.filter {
            store.searchText.isEmpty ||
            $0.name.localizedCaseInsensitiveContains(store.searchText) ||
            $0.category.localizedCaseInsensitiveContains(store.searchText)
        }
    }
    private var shown: [MenuItem] {
        searched.filter { category == "All" || $0.category == category }
    }

    var body: some View {
        VStack(spacing: 0) {
            DNHeader()
            BranchBar()
            if segment == "Reserve" {
                ReserveView()
            } else if segment == "Offers" {
                OffersView()
            } else {
                menuScroll
            }
        }
        .background(DN.cream)
        .task {
            if let live = try? await FirestoreREST.fetchMenu(), !live.isEmpty {
                store.menu = live
                store.usingSampleMenu = false
            }
        }
    }

    private var menuScroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                segmentBar
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(store.categories, id: \.self) { cat in
                            CategoryTile(name: cat, selected: category == cat) {
                                withAnimation { category = cat }
                            }
                        }
                    }
                    .padding(.horizontal, 2).padding(.vertical, 2)
                }
                if store.usingSampleMenu {
                    Label(store.firebaseConfigured ? "Live menu from Firestore menuItems (delhinightsapps)." : "Sample menu. Add the real GoogleService-Info.plist for the live menu.",
                          systemImage: "info.circle.fill")
                        .font(.caption2).foregroundStyle(DN.muted)
                }
                if category == "All" && store.searchText.isEmpty {
                    Text("Special Offers").font(.title3.bold()).foregroundStyle(DN.ink)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 13) {
                            ForEach(store.menu.filter(\.isSpecialOffer)) { item in
                                DishCard(item: item).frame(width: 168)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                    Text("Popular Dishes").font(.title3.bold()).foregroundStyle(DN.ink)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 13) {
                        ForEach(store.menu.filter(\.isPopular)) { item in DishCard(item: item) }
                    }
                } else {
                    Text(category == "All" ? "Results" : category)
                        .font(.title3.bold()).foregroundStyle(DN.ink)
                    if shown.isEmpty {
                        Text("No dishes found.").foregroundStyle(DN.muted)
                    }
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 13) {
                        ForEach(shown) { item in DishCard(item: item) }
                    }
                }
            }
            .padding(14)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.visible)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Flutter segment: Menu / Reserve (badge) / Pickup (badge) / Offers.
    private var segmentBar: some View {
        HStack(spacing: 0) {
            segmentItem("Menu", "fork.knife", badge: 0)
            segmentItem("Reserve", "chair.fill", badge: store.orders.count)
            segmentItem("Pickup", "takeoutbag.and.cup.and.straw.fill", badge: store.cartCount)
            segmentItem("Offers", "gift.fill", badge: 0)
        }
        .padding(5)
        .background(.white, in: Capsule())
        .overlay(Capsule().stroke(DN.border, lineWidth: 1))
    }

    private func segmentItem(_ label: String, _ system: String, badge: Int) -> some View {
        Button {
            if label == "Pickup" {
                store.showCart = true
            } else {
                withAnimation { segment = label }
            }
        } label: {
            ZStack(alignment: .topTrailing) {
                HStack(spacing: 5) {
                    Image(systemName: system).font(.caption.bold())
                    Text(label).font(.subheadline.bold()).lineLimit(1)
                }
                .foregroundStyle(segment == label ? .white : DN.green)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(segment == label ? DN.green : .clear, in: Capsule())
                if badge > 0 {
                    Text("\(badge)").font(.system(size: 10, weight: .black)).foregroundStyle(DN.green)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(DN.gold, in: Capsule())
                        .offset(x: -4, y: -4)
                }
            }
        }
    }
}
