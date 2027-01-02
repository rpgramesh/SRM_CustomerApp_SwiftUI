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
    static let buildMarker = "Scroll-fix build 8"
}

func aud(_ value: Double) -> String {
    String(format: "A$%.2f", value)
}

/// Every vertical page scrolls through this wrapper. GeometryReader gives
/// ScrollView an exact viewport height; without it, a page VStack can size
/// the ScrollView to its full content height, so there is nothing to scroll.
struct DNScrollView<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        GeometryReader { geo in
            ScrollView(.vertical, showsIndicators: true) {
                content()
                    .frame(minHeight: geo.size.height, alignment: .top)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .scrollBounceBehavior(.always)
        }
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

/// Flutter header: DN logo, search pill, QR, cart + favourite badges, profile.
struct DNHeader: View {
    @EnvironmentObject var store: AppStore
    var title: String? = nil
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image("DNLogo").resizable().scaledToFit().frame(width: 42, height: 42)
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
                .padding(.horizontal, 12).padding(.vertical, 10)
                .background(.white, in: Capsule())
                Button { store.showQR = true } label: {
                    Image(systemName: "qrcode").font(.title3.bold()).foregroundStyle(DN.gold)
                }
                headerIcon("cart.fill", badge: store.cartCount) { store.showCart = true }
                headerIcon("heart", badge: store.favourites.count) { store.showFavourites = true }
                Button { store.showProfile = true } label: {
                    Image(systemName: "person").font(.title3).foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            if let title {
                Text(title).font(.headline).foregroundStyle(.white)
                    .padding(.bottom, 10)
            }
        }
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

/// Flutter branch bar: pin, "Delhi Nights - Cobblebank", chevron.
struct BranchBar: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        Menu {
            ForEach(Branch.all) { branch in
                Button { store.branch = branch } label: {
                    Label("Delhi Nights - \(branch.name)",
                          systemImage: store.branch.id == branch.id ? "checkmark.circle.fill" : "mappin.circle")
                }
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "mappin.and.ellipse").foregroundStyle(DN.gold)
                Text("Delhi Nights - \(store.branch.name)")
                    .font(.subheadline.bold()).foregroundStyle(.white)
                Spacer()
                Text(DN.buildMarker).font(.caption2.bold()).foregroundStyle(DN.gold)
                Image(systemName: "chevron.down").font(.caption.bold()).foregroundStyle(DN.gold)
            }
            .padding(.horizontal, 16).padding(.vertical, 11)
            .background(DN.green)
        }
    }
}

/// Flutter bottom bar: Menu / Offers / Home (DN logo) / Voice (gold mic) / Reorder / More.
struct DNBottomBar: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            item(0, "Menu", "square.grid.2x2.fill")
            item(1, "Offers", "tag.fill")
            Button { store.tab = 2 } label: {
                VStack(spacing: 2) {
                    Image("DNLogo").resizable().scaledToFit()
                        .frame(width: 44, height: 44)
                        .padding(3)
                        .background(store.tab == 2 ? DN.green : .white,
                                    in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 13).stroke(DN.gold, lineWidth: 1.5))
                        .offset(y: -8)
                    Text("Home").font(.caption2.bold())
                        .foregroundStyle(store.tab == 2 ? DN.green : DN.muted)
                        .offset(y: -6)
                }
                .frame(maxWidth: .infinity)
            }
            Button { store.tab = 3 } label: {
                VStack(spacing: 2) {
                    Image(systemName: "mic.fill")
                        .font(.headline).foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(LinearGradient(colors: [DN.gold, .orange], startPoint: .top, endPoint: .bottom), in: Circle())
                        .shadow(color: DN.gold.opacity(0.5), radius: 8, y: 4)
                        .offset(y: -8)
                    Text("Voice").font(.caption2.bold())
                        .foregroundStyle(store.tab == 3 ? DN.green : DN.muted)
                        .offset(y: -6)
                }
                .frame(maxWidth: .infinity)
            }
            item(4, "Reorder", "arrow.counterclockwise")
            item(5, "More", "ellipsis")
        }
        .padding(.horizontal, 6).padding(.top, 8).padding(.bottom, 4)
        .background(.white)
        .overlay(alignment: .top) { Rectangle().fill(DN.border).frame(height: 1) }
        .shadow(color: .black.opacity(0.08), radius: 10, y: -4)
    }
    private func item(_ index: Int, _ label: String, _ system: String) -> some View {
        Button { store.tab = index } label: {
            VStack(spacing: 3) {
                Image(systemName: system).font(.headline)
                Text(label).font(.caption2.bold())
            }
            .foregroundStyle(store.tab == index ? DN.green : DN.muted)
            .frame(maxWidth: .infinity)
            .padding(.bottom, 2)
        }
    }
}
