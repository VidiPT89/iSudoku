import SwiftUI

/// Soft ambient glow behind menu-style screens, matching the web app's radial accent glow.
struct BackgroundGlow: View {
    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            RadialGradient(
                colors: [Theme.accent.opacity(0.06), Theme.accent.opacity(0.0)],
                center: .init(x: 0.5, y: 0.15),
                startRadius: 10,
                endRadius: 480
            )
            .ignoresSafeArea()
            RadialGradient(
                colors: [Theme.accentDark.opacity(0.025), Color.clear],
                center: .init(x: 0.85, y: 0.9),
                startRadius: 10,
                endRadius: 420
            )
            .ignoresSafeArea()
        }
    }
}

struct BrandLogo: View {
    var size: CGFloat = 40

    var body: some View {
        HStack(spacing: 0) {
            Text("i")
                .font(.system(size: size, weight: .bold, design: .rounded))
                .foregroundColor(Theme.accent)
            Text("Sudoku")
                .font(.system(size: size, weight: .bold, design: .rounded))
                .foregroundColor(Theme.text)
        }
    }
}

/// 44pt round icon button used for back / new-game controls in screen headers.
struct CircleIconButton: View {
    let systemName: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .foregroundColor(Theme.text)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.bgPanel2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Header with a back button over a scrolling column of cards.
struct ScreenScaffold<Content: View>: View {
    @EnvironmentObject var loc: Localization
    let title: String
    let onBack: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            BackgroundGlow()
            VStack(spacing: 0) {
                HStack {
                    CircleIconButton(systemName: "chevron.left", label: loc.t("backToMenu"), action: onBack)
                    Text(title)
                        .font(.scaled(18, .bold))
                        .foregroundColor(Theme.text)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 14)
                ScrollView {
                    VStack(spacing: 14) { content }
                        .frame(maxWidth: 560)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 40)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(.caption, weight: .bold))
            .textCase(.uppercase)
            .foregroundColor(Theme.textFaint)
            .accessibilityAddTraits(.isHeader)
    }
}

struct StatTile: View {
    let label: String
    let value: String
    var body: some View {
        VStack(spacing: 4) {
            Text(value).font(.system(.title2, design: .rounded, weight: .bold)).foregroundColor(Theme.accent)
            Text(label).font(.system(.caption, weight: .medium)).foregroundColor(Theme.textDim).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .cardStyle()
        .accessibilityElement(children: .combine)
    }
}

extension View {
    func cardStyle() -> some View {
        padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.bgPanel2))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border, lineWidth: 1))
    }
}

struct FooterCredits: View {
    @EnvironmentObject var loc: Localization

    var body: some View {
        VStack(spacing: 6) {
            Text(loc.t("developedBy"))
                .foregroundColor(Theme.textDim)
            Text("David Arsénio Martins")
                .fontWeight(.semibold)
                .foregroundColor(Theme.text)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) { links }
                VStack(spacing: 0) { links }
            }
        }
        .font(.scaled(12))
        .padding(.bottom, 14)
    }

    @ViewBuilder
    private var links: some View {
        link("ividi.dev", "https://ividi.dev/")
        link("GitHub", "https://github.com/VidiPT89/")
        link(loc.t("privacy"), "https://github.com/VidiPT89/iSudoku/blob/main/PRIVACY.md")
    }

    private func link(_ title: String, _ url: String) -> some View {
        Link(destination: URL(string: url)!) {
            Text(title).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
        .foregroundColor(Theme.accent)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, weight: .semibold))
            .foregroundColor(Theme.bg)
            .frame(maxWidth: 340)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: Theme.radius)
                    .fill(Theme.accent)
                    .shadow(color: Theme.accentGlow, radius: configuration.isPressed ? 2 : 6, y: 4)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, weight: .semibold))
            .foregroundColor(Theme.text)
            .frame(maxWidth: 340)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: Theme.radius)
                    .fill(Theme.bgPanel2)
                    .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.borderStrong, lineWidth: 1))
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct GhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, weight: .medium))
            .foregroundColor(Theme.textDim)
            .frame(maxWidth: 340)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: Theme.radius)
                    .fill(configuration.isPressed ? Theme.bgPanel : Color.clear)
                    .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.border, lineWidth: 1))
            )
    }
}
