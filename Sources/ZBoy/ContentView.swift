import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            ZStack {
                Color.black
                    .ignoresSafeArea()
                VStack(spacing: 0) {
                    header
                    Spacer()
                    emptyState
                    Spacer()
                    footer
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .frame(maxWidth: 720)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("ZBoy")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Text("EARLY BUILD")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundStyle(.gray)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color.white.opacity(0.08))
                    .clipShape(Capsule())
            }
            Text("Game Boy Emulator")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.gray)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            Image(systemName: "gamecontroller")
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(.white.opacity(0.75))
                .frame(width: 104, height: 104)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 28))
            VStack(spacing: 8) {
                Text("No Game Loaded")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                Text("Your Game Boy library will appear here once cartridge loading is implemented.")
                    .font(.system(size: 14))
                    .foregroundStyle(.gray)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .frame(maxWidth: 340)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Text("ZBOY")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(2)
                .foregroundStyle(.gray.opacity(0.8))
            Text("A Game Boy emulator for iOS")
                .font(.system(size: 12))
                .foregroundStyle(.gray.opacity(0.65))
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    ContentView()
}
