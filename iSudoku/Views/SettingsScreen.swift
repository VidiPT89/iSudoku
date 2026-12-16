import SwiftUI

/// Language, appearance and game preferences. Every choice applies at once and is remembered.
struct SettingsScreen: View {
    @EnvironmentObject var loc: Localization
    @AppStorage(Appearance.key) private var appearance = Appearance.system
    @AppStorage(SoundManager.enabledKey) private var soundOn = true
    @AppStorage(Haptics.enabledKey) private var hapticsOn = true
    @AppStorage(GameView.digitFirstKey) private var digitFirst = false
    let onBack: () -> Void

    var body: some View {
        ScreenScaffold(title: loc.t("settings"), onBack: onBack) {
            section(loc.t("language")) {
                Picker(loc.t("language"), selection: Binding(get: { loc.choice }, set: { loc.choice = $0 })) {
                    Text(loc.t("automatic")).tag(Lang?.none)
                    Text("Português").tag(Lang?.some(.pt))
                    Text("English").tag(Lang?.some(.en))
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            section(loc.t("appearance")) {
                Picker(loc.t("appearance"), selection: $appearance) {
                    Text(loc.t("themeSystem")).tag(Appearance.system)
                    Text(loc.t("themeLight")).tag(Appearance.light)
                    Text(loc.t("themeDark")).tag(Appearance.dark)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            section(loc.t("gameSection")) {
                row(loc.t("sound"), isOn: $soundOn)
                if Haptics.isSupported {
                    Divider()
                    row(loc.t("haptics"), isOn: $hapticsOn)
                }
                Divider()
                row(loc.t("digitFirst"), isOn: $digitFirst)
                Text(loc.t("digitFirstBody"))
                    .font(.system(.footnote))
                    .foregroundColor(Theme.textDim)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func row(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title).font(.system(.body)).foregroundColor(Theme.text).frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .tint(Theme.accent)
    }

    private func section<V: View>(_ title: String, @ViewBuilder content: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: title)
            content()
        }
        .cardStyle()
    }
}
