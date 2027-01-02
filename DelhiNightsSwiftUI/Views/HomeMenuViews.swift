import SwiftUI

enum HomeMode { case home, menu }

struct DishCard: View {
    @EnvironmentObject var store: AppStore
    let item: MenuItem
    var mode: CartMode? = nil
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
                    StepperControl(item: item, mode: mode)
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
    var mode: CartMode? = nil
    var body: some View {
        let qty = store.quantity(of: item, mode: mode)
        if qty == 0 {
            Button { withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { store.add(item, mode: mode) } } label: {
                Image(systemName: "plus").font(.headline.bold()).foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(DN.green, in: Circle())
                    .shadow(color: DN.green.opacity(0.35), radius: 7, y: 4)
            }
            .disabled(!item.isAvailable)
        } else {
            HStack(spacing: 12) {
                Button { store.setQuantity(item, qty - 1, mode: mode) } label: { Image(systemName: "minus") }
                Text("\(qty)").font(.subheadline.bold()).frame(minWidth: 16)
                Button { store.add(item, mode: mode) } label: { Image(systemName: "plus") }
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
            if segment != "Menu" {
                segmentBar.padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 4)
            }
            if segment == "Reserve" {
                ReserveView()
            } else if segment == "Offers" {
                OffersView(embedded: true)
            } else if segment == "Pickup" {
                PickupView { segment = "Menu" }
            } else {
                menuScroll
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(DN.cream)
        .task {
            if let live = try? await FirestoreREST.fetchMenu(), !live.isEmpty {
                store.menu = live
                store.usingSampleMenu = false
            }
        }
    }

    private var menuScroll: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 15) {
                if store.cartMode == .reserve {
                    Label("Adding to Reserve pre-order (\(store.reserveCartCount)) - Pickup cart (\(store.pickupCartCount)) is separate", systemImage: "chair.fill")
                        .font(.caption.bold()).foregroundStyle(DN.green)
                        .padding(11).frame(maxWidth: .infinity, alignment: .leading).dnCard()
                }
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
                Label(store.storeSettings.statusText, systemImage: store.storeClosedNow ? "clock.badge.exclamationmark" : "checkmark.circle.fill")
                    .font(.caption.bold()).foregroundStyle(store.storeClosedNow ? .red : DN.green)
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
                        ForEach(store.menu.filter(\.isPopular).isEmpty ? Array(store.menu.prefix(6)) : store.menu.filter(\.isPopular)) { item in DishCard(item: item) }
                    }
                    Text("All Dishes").font(.title3.bold()).foregroundStyle(DN.ink)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 13) {
                        ForEach(store.menu) { item in DishCard(item: item) }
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
                ScrollTestFooter()
            }
            .padding(14)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.visible)
        .scrollBounceBehavior(.always)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Flutter segment: Menu / Reserve (badge) / Pickup (badge) / Offers.
    private var segmentBar: some View {
        HStack(spacing: 0) {
            segmentItem("Menu", "fork.knife", badge: 0)
            segmentItem("Reserve", "chair.fill", badge: store.reserveCartCount, showBadge: true)
            segmentItem("Pickup", "takeoutbag.and.cup.and.straw.fill", badge: store.pickupCartCount, showBadge: true)
            segmentItem("Offers", "gift.fill", badge: 0)
        }
        .padding(5)
        .background(.white, in: Capsule())
        .overlay(Capsule().stroke(DN.border, lineWidth: 1))
    }

    private func segmentItem(_ label: String, _ system: String, badge: Int, showBadge: Bool = false) -> some View {
        Button {
            // Switching segments never moves items between carts.
            if label == "Reserve" { store.cartMode = .reserve }
            else if label == "Pickup" || label == "Offers" { store.cartMode = .pickup }
            withAnimation { segment = label }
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
                if showBadge || badge > 0 {
                    Text("\(badge)").font(.system(size: 10, weight: .black)).foregroundStyle(DN.green)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(DN.gold, in: Capsule())
                        .offset(x: -4, y: -4)
                }
            }
        }
    }
}


/// Pickup segment (Flutter screenshot): pickup time, order items,
/// browse menu, popular fill - no half-empty page.
struct PickupView: View {
    @EnvironmentObject var store: AppStore
    var browseMenu: () -> Void
    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 15) {
                    HStack(spacing: 13) {
                        Image(systemName: "storefront.fill").foregroundStyle(.white)
                            .frame(width: 48, height: 48).background(DN.green, in: Circle())
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Pickup · \(store.storeSettings.prepMinutes + (store.storeSettings.busyMode ? store.storeSettings.busyExtraMinutes : 0)) mins")
                                .font(.headline)
                            Text(store.storeSettings.statusText)
                                .font(.caption).foregroundStyle(store.storeClosedNow ? .red : DN.muted)
                        }
                        Spacer()
                        Text(store.pickupTime.formatted(date: .omitted, time: .shortened))
                            .font(.subheadline.bold()).foregroundStyle(DN.green)
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .overlay(Capsule().stroke(DN.border))
                    }
                    .padding(15).dnCard()

                    let slots = store.storeSettings.pickupSlots()
                    if !slots.isEmpty {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                            ForEach(slots.prefix(9), id: \.self) { slot in
                                Button { store.pickupTime = slot } label: {
                                    Text(slot.formatted(date: .omitted, time: .shortened))
                                        .font(.caption.bold())
                                        .foregroundStyle(store.pickupTime == slot ? .white : DN.green)
                                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                                        .background(store.pickupTime == slot ? DN.green : .white, in: Capsule())
                                        .overlay(Capsule().stroke(DN.border))
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 11) {
                        HStack {
                            Label("Order Items (\(store.pickupCartCount))", systemImage: "fork.knife")
                                .font(.headline).foregroundStyle(DN.green)
                            Spacer()
                            Button("Browse Menu") { browseMenu() }
                                .font(.caption.bold()).foregroundStyle(.white)
                                .padding(.horizontal, 15).padding(.vertical, 9)
                                .background(DN.green, in: Capsule())
                        }
                        if store.cart.isEmpty {
                            Text("Browse the menu and add items. They will show here.")
                                .font(.caption).foregroundStyle(DN.muted)
                            Text("No items selected yet.").font(.subheadline.bold())
                        } else {
                            ForEach(store.cart) { line in
                                HStack(spacing: 11) {
                                    ThumbImage(imageURL: line.item.imageURL, emoji: line.item.emoji)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(line.quantity) × \(line.item.name)").font(.subheadline.bold()).lineLimit(1)
                                        Text(aud(line.total)).font(.caption).foregroundStyle(DN.muted)
                                    }
                                    Spacer()
                                    StepperControl(item: line.item, mode: .pickup)
                                }
                            }
                            Divider()
                            HStack {
                                Text("Total (GST included)").font(.headline)
                                Spacer()
                                Text(aud(store.total)).font(.headline).foregroundStyle(DN.green)
                            }
                            Text("Pickup fee FREE · no delivery fee, no added tax")
                                .font(.caption2).foregroundStyle(DN.muted)
                        }
                    }
                    .padding(15).dnCard()

                    Text("Popular for pickup").font(.title3.bold())
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 13) {
                        ForEach(store.menu.filter(\.isPopular).isEmpty ? Array(store.menu.prefix(4)) : Array(store.menu.filter(\.isPopular).prefix(4))) { item in
                            DishCard(item: item, mode: .pickup)
                        }
                    }
                }
                .padding(14).padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.visible)
            .scrollBounceBehavior(.always)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DN.cream)
            Button { if store.cartCount > 0 { store.showCart = true } else { browseMenu() } } label: {
                HStack {
                    Text(store.cartCount > 0 ? "Checkout pickup" : "Add items to checkout").fontWeight(.bold)
                    Spacer()
                    Text(aud(store.total)).fontWeight(.black)
                }
                .foregroundStyle(.white).padding(.horizontal, 20).padding(.vertical, 16)
                .background(store.cartCount > 0 ? DN.green : DN.muted,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .padding(14).background(.white)
        }
        .onAppear {
            if let first = store.storeSettings.pickupSlots().first,
               store.pickupTime < Date() || !store.storeSettings.isWithinHours(store.pickupTime) {
                store.pickupTime = first
            }
        }
    }
}
