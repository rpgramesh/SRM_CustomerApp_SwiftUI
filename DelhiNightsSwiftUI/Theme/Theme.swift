import SwiftUI

enum DN {
    static let cream = Color(red: 0.969, green: 0.953, blue: 0.937)      // #F7F3EF
    static let green = Color(red: 0.090, green: 0.239, blue: 0.165)      // #173D2A
    static let deepGreen = Color(red: 0.051, green: 0.145, blue: 0.102)
    static let gold = Color(red: 0.788, green: 0.635, blue: 0.153)       // #C9A227
    static let border = Color(red: 0.890, green: 0.835, blue: 0.722)     // #E3D5B8
    static let ink = Color(red: 0.11, green: 0.14, blue: 0.12)
    static let muted = Color(red: 0.42, green: 0.45, blue: 0.43)
    static let cardRadius: CGFloat = 20
    // Visible build marker: proves the parity build is the one running.
    static let buildMarker = "White-pill-nav build 23"
}

func aud(_ value: Double) -> String {
    String(format: "A$%.2f", value)
}

/// Visible end marker proving a page really scrolled to its bottom (build 9).
struct ScrollTestFooter: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(DN.green)
            Text("Scroll test passed - bottom reached").font(.subheadline.bold()).foregroundStyle(DN.green)
            Text(DN.buildMarker).font(.caption.bold()).foregroundStyle(DN.muted)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 22)
        .background(DN.gold.opacity(0.16), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// 3D tilt that follows a drag, then springs back. Used on dish / offer cards.
struct Tilt3D: ViewModifier {
    @State private var tilt: CGSize = .zero
    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(Double(tilt.height) / -6), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
            .rotation3DEffect(.degrees(Double(tilt.width) / 6), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
            .shadow(color: DN.green.opacity(0.18), radius: 14, x: tilt.width / 4, y: 10)
    }
}

extension View {
    func tilt3D() -> some View { modifier(Tilt3D()) }
    func dnCard() -> some View {
        self.background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: DN.cardRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: DN.cardRadius, style: .continuous).stroke(DN.border, lineWidth: 1))
            .shadow(color: DN.green.opacity(0.08), radius: 10, y: 5)
    }
}

struct TinyIcon: View {
    let system: String
    let tint: Color
    var body: some View {
        Image(systemName: system)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(tint)
            .frame(width: 28, height: 28)
            .background(tint.opacity(0.15), in: Circle())
    }
}

struct GoldButton: View {
    let title: String
    var system: String? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let system { Image(systemName: system) }
                Text(title).fontWeight(.bold)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(LinearGradient(colors: [DN.green, DN.deepGreen], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(DN.gold.opacity(0.7), lineWidth: 1))
            .shadow(color: DN.green.opacity(0.3), radius: 10, y: 6)
        }
        .buttonStyle(.plain)
    }
}

extension DN {
    static let brown = Color(red: 0.62, green: 0.20, blue: 0.04)   // payment header, as Flutter
    static let orange = Color(red: 0.96, green: 0.32, blue: 0.05)  // success button, as Flutter
}

/// Real dish photo when the item has one; DN logo fallback otherwise,
/// exactly like Flutter (Palak Paneer shows the logo).
struct DishImage: View {
    let item: MenuItem
    var height: CGFloat = 104
    var body: some View {
        ZStack {
            Color(red: 0.97, green: 0.94, blue: 0.90)
            if let urlString = item.imageURL, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Image("DNLogo").resizable().scaledToFit().padding(18)
                    }
                }
            } else {
                Image("DNLogo").resizable().scaledToFit().padding(18)
            }
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .clipped()
    }
}

struct ThumbImage: View {
    let imageURL: String?
    let emoji: String
    var size: CGFloat = 52
    var body: some View {
        ZStack {
            Color(red: 0.97, green: 0.94, blue: 0.90)
            if let imageURL, let url = URL(string: imageURL) {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Image("DNLogo").resizable().scaledToFit().padding(6)
                    }
                }
            } else {
                Image("DNLogo").resizable().scaledToFit().padding(6)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct VegDot: View {
    let vegetarian: Bool
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 3).stroke(vegetarian ? .green : .red, lineWidth: 1.5)
                .frame(width: 13, height: 13)
            Circle().fill(vegetarian ? .green : .red).frame(width: 6, height: 6)
        }
    }
}

/// Compact header (build 17): no top-left logo. Row 1 merges the branch
/// selector beside QR/cart/favourite/profile (badges kept) with the build
/// marker; row 2 is the full-width search pill (+ page title when given).
struct DNHeader: View {
    @EnvironmentObject var store: AppStore
    var title: String? = nil
    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 9) {
                Menu {
                    ForEach(Branch.all) { branch in
                        Button { store.branch = branch } label: {
                            Label("Delhi Nights - \(branch.name)",
                                  systemImage: store.branch.id == branch.id ? "checkmark.circle.fill" : "mappin.circle")
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "mappin.and.ellipse").font(.caption.bold()).foregroundStyle(DN.gold)
                        Text(store.branch.name).font(.subheadline.bold()).foregroundStyle(.white).lineLimit(1)
                        Image(systemName: "chevron.down").font(.caption2.bold()).foregroundStyle(DN.gold)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(.white.opacity(0.14), in: Capsule())
                    .overlay(Capsule().stroke(DN.gold.opacity(0.55), lineWidth: 1))
                }
                Spacer(minLength: 4)
                Text(DN.buildMarker).font(.caption2.bold()).foregroundStyle(DN.gold).lineLimit(1)
                Button { store.showQR = true } label: {
                    Image(systemName: "qrcode").font(.title3.bold()).foregroundStyle(DN.gold)
                }
                headerIcon("cart.fill", badge: store.cartCount) { store.showCart = true }
                headerIcon("heart", badge: store.favourites.count) { store.showFavourites = true }
                Button { store.showProfile = true } label: {
                    Image(systemName: "person").font(.title3).foregroundStyle(.white)
                }
            }
            HStack(spacing: 8) {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass").foregroundStyle(DN.muted)
                    TextField("Search dishes", text: $store.searchText)
                        .font(.subheadline)
                        .autocorrectionDisabled()
                    if !store.searchText.isEmpty {
                        Button { store.searchText = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(DN.muted)
                        }
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 9)
                .background(.white, in: Capsule())
                if let title {
                    Text(title).font(.caption.bold()).foregroundStyle(DN.green)
                        .padding(.horizontal, 10).padding(.vertical, 7)
                        .background(DN.gold, in: Capsule())
                        .lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 9)
        .background(DN.green)
        .overlay(alignment: .bottom) { Rectangle().fill(DN.gold).frame(height: 1.5) }
    }
    private func headerIcon(_ system: String, badge: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: system).font(.title3).foregroundStyle(.white)
                    .padding(3)
                if badge > 0 {
                    Text("\(badge)").font(.system(size: 10, weight: .black)).foregroundStyle(.white)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(.red, in: Capsule())
                        .offset(x: 7, y: -6)
                }
            }
        }
    }
}

/// White floating-pill bottom bar (build 23, restored): white pill rounded
/// on all four corners with gold border and soft shadow. Selected tab
/// raised as a larger rounded square (four curved corners, never a circle)
/// with a white ring overlapping the pill top, unselected tabs as
/// colourful rounded icon tiles.
/// Home always shows the exact DN logo on dark green.
/// Slots unchanged:
/// Menu / Offers / Home (DN logo) / Voice (gold mic) / Reorder / More.
struct DNBottomBar: View {
    @EnvironmentObject var store: AppStore

    private struct Slot {
        let index: Int
        let label: String
        let system: String
        let colors: [Color]
    }

    private var slots: [Slot] {
        [
            Slot(index: 0, label: "Menu", system: "square.grid.2x2.fill",
                 colors: [Color(red: 0.16, green: 0.72, blue: 0.55), Color(red: 0.05, green: 0.48, blue: 0.38)]),
            Slot(index: 1, label: "Offers", system: "tag.fill",
                 colors: [Color(red: 0.98, green: 0.45, blue: 0.35), Color(red: 0.85, green: 0.20, blue: 0.30)]),
            Slot(index: 2, label: "Home", system: "house.fill",
                 colors: [DN.green, DN.deepGreen]),
            Slot(index: 3, label: "Voice", system: "mic.fill",
                 colors: [Color(red: 0.99, green: 0.72, blue: 0.20), DN.orange]),
            Slot(index: 4, label: "Reorder", system: "arrow.counterclockwise",
                 colors: [Color(red: 0.35, green: 0.55, blue: 0.95), Color(red: 0.20, green: 0.32, blue: 0.80)]),
            Slot(index: 5, label: "More", system: "ellipsis",
                 colors: [Color(red: 0.62, green: 0.42, blue: 0.95), Color(red: 0.42, green: 0.24, blue: 0.82)]),
        ]
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(slots, id: \.index) { slot in
                item(slot)
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous)
            .stroke(DN.border, lineWidth: 1))
        .shadow(color: DN.green.opacity(0.14), radius: 14, y: 6)
        .padding(.horizontal, 12)
        .padding(.top, 26)
        .padding(.bottom, 10)
    }

    private func badge(for index: Int) -> Int {
        switch index {
        case 4: return store.orders.filter { $0.status != .completed && $0.status != .cancelled }.count
        case 5: return store.unreadNotifications
        default: return 0
        }
    }

    private func item(_ slot: Slot) -> some View {
        let selected = store.tab == slot.index
        return Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) { store.tab = slot.index }
        } label: {
            VStack(spacing: 3) {
                ZStack(alignment: .topTrailing) {
                    if selected {
                        // Raised rounded square (four curved corners, not a
                        // circle) with white ring overlapping the pill top.
                        // Home: exact DN logo on dark green, same as the
                        // reference. Others keep their colourful tile colour.
                        ZStack {
                            RoundedRectangle(cornerRadius: 17, style: .continuous)
                                .fill(LinearGradient(colors: slot.colors,
                                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                            icon(slot, selected: true)
                        }
                        .frame(width: 54, height: 54)
                        .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .stroke(Color.white, lineWidth: 2.5))
                        .shadow(color: slot.colors.last!.opacity(0.40), radius: 9, y: 5)
                        .offset(y: -24)
                    } else {
                        // Colourful rounded icon tile.
                        ZStack {
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(LinearGradient(colors: slot.colors,
                                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                            icon(slot, selected: false)
                        }
                        .frame(width: 40, height: 40)
                        .shadow(color: slot.colors.last!.opacity(0.35), radius: 6, y: 3)
                    }
                    if badge(for: slot.index) > 0 {
                        Text("\(badge(for: slot.index))")
                            .font(.system(size: 10, weight: .black)).foregroundStyle(.white)
                            .padding(.horizontal, 5).padding(.vertical, 1)
                            .background(.red, in: Capsule())
                            .overlay(Capsule().stroke(Color.white, lineWidth: 1.5))
                            .offset(x: 8, y: selected ? -30 : -7)
                    }
                }
                .frame(height: 44)
                Text(slot.label)
                    .font(.caption2.bold())
                    .foregroundStyle(selected ? DN.green : DN.muted)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func icon(_ slot: Slot, selected: Bool) -> some View {
        if slot.index == 2 {
            // Home keeps the exact DN logo directly on the dark-green
            // rounded square, selected or not - no white circle behind it.
            Image("DNLogo").resizable().scaledToFit()
                .frame(width: selected ? 42 : 32, height: selected ? 42 : 32)
        } else {
            Image(systemName: slot.system)
                .font(.system(size: selected ? 22 : 18, weight: .bold))
                .foregroundStyle(.white)
        }
    }
}
