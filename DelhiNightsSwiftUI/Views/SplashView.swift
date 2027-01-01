import SwiftUI

/// Animated splash: 3D rotating DN coin, steam, gold bar.
/// Full logo asset replaces the coin once copied from the Flutter repo
/// (assets/images/delhinightslogo.png) - see README.
struct SplashView: View {
    @State private var spin = false
    @State private var rise = false
    var body: some View {
        ZStack {
            LinearGradient(colors: [DN.green, DN.deepGreen], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            ForEach(0..<14, id: \.self) { i in
                Circle()
                    .fill(DN.gold.opacity(0.16))
                    .frame(width: CGFloat(8 + (i % 4) * 7))
                    .offset(x: CGFloat((i * 53) % 320 - 160), y: rise ? -340 : 340)
                    .animation(.easeInOut(duration: 2.6).repeatForever(autoreverses: false)
                        .delay(Double(i) * 0.18), value: rise)
            }
            VStack(spacing: 18) {
                ZStack {
                    Circle().fill(LinearGradient(colors: [DN.gold, Color.orange], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 132, height: 132)
                        .shadow(color: .black.opacity(0.35), radius: 18, y: 12)
                    Text("🌶️").font(.system(size: 62))
                }
                .rotation3DEffect(.degrees(spin ? 360 : 0), axis: (x: 0.25, y: 1, z: 0), perspective: 0.55)
                .animation(.easeInOut(duration: 1.6), value: spin)
                Text("DELHI NIGHTS")
                    .font(.system(size: 34, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .tracking(3)
                Text("Taste the Tradition")
                    .font(.headline).foregroundStyle(DN.gold)
                Capsule().fill(DN.gold).frame(width: rise ? 150 : 30, height: 5)
                    .animation(.easeOut(duration: 1.2), value: rise)
            }
        }
        .onAppear { spin = true; rise = true }
    }
}
