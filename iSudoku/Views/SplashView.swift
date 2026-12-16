import SwiftUI

struct SplashView: View {
    @EnvironmentObject var loc: Localization
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onFinish: () -> Void

    @State private var appeared = false
    @State private var finished = false

    var body: some View {
        ZStack {
            BackgroundGlow()

            VStack(spacing: 22) {
                Spacer()

                Image("BrandIcon")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 128, height: 128)
                    .clipShape(RoundedRectangle(cornerRadius: 29, style: .continuous))
                    .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared || reduceMotion ? 0 : 12)
                    .accessibilityHidden(true)

                BrandLogo(size: 52)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared || reduceMotion ? 0 : 12)

                Text(loc.t("menuSubtitle"))
                    .font(.scaled(16))
                    .foregroundColor(Theme.textDim)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                    .opacity(appeared ? 1 : 0)

                VStack(spacing: 4) {
                    Text(loc.t("developedBy"))
                        .font(.scaled(13))
                        .foregroundColor(Theme.textFaint)
                    Text("David Arsénio Martins")
                        .font(.scaled(15, .semibold))
                        .foregroundColor(Theme.text)
                    HStack(spacing: 6) {
                        Link("ividi.dev", destination: URL(string: "https://ividi.dev/")!)
                        Text("·").foregroundColor(Theme.textFaint)
                        Link("github.com/VidiPT89", destination: URL(string: "https://github.com/VidiPT89/")!)
                    }
                    .font(.scaled(13))
                    .foregroundColor(Theme.accent)
                }
                .padding(.top, 18)
                .opacity(appeared ? 1 : 0)

                Spacer()

                Text(loc.t("tapToContinue"))
                    .font(.scaled(13, .medium))
                    .foregroundColor(Theme.textFaint)
                    .padding(.bottom, 30)
                    .opacity(appeared ? 0.8 : 0)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .onAppear {
            withAnimation(.easeOut(duration: 0.7)) { appeared = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { finish() }
        }
    }

    /// The timer and a tap can both fire; only the first may leave the splash, otherwise a
    /// late timer would yank the player back to the menu from a game they already started.
    private func finish() {
        guard !finished else { return }
        finished = true
        onFinish()
    }
}
