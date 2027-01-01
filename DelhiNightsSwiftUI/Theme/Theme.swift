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
}

func aud(_ value: Double) -> String {
    String(format: "A$%.2f", value)
}

/// 3D tilt that follows a drag, then springs back. Used on dish / offer cards.
struct Tilt3D: ViewModifier {
    @State private var tilt: CGSize = .zero
    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(Double(tilt.height) / -6), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
            .rotation3DEffect(.degrees(Double(tilt.width) / 6), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
            .shadow(color: DN.green.opacity(0.18), radius: 14, x: tilt.width / 4, y: 10)
            .gesture(
                DragGesture(minimumDistance: 14)
                    .onChanged { v in
                        tilt = CGSize(width: max(-36, min(36, v.translation.width)),
                                      height: max(-36, min(36, v.translation.height)))
                    }
                    .onEnded { _ in withAnimation(.spring(response: 0.45, dampingFraction: 0.6)) { tilt = .zero } }
            )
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
