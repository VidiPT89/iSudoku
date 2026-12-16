import SwiftUI

@main
struct iSudokuApp: App {
    @AppStorage(Appearance.key) private var appearance = Appearance.system

    init() {
        #if DEBUG
        // UI tests start from a clean slate.
        if CommandLine.arguments.contains("--reset"), let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        }
        #endif
        SaveStore.migrate()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                #if os(macOS)
                // preferredColorScheme(nil) does not always go back to the system theme on macOS.
                .onAppear { NSApp.appearance = appearance.nsAppearance }
                .onChange(of: appearance) { NSApp.appearance = $0.nsAppearance }
                .frame(minWidth: 480, minHeight: 720)
                #else
                .preferredColorScheme(appearance.colorScheme)
                #endif
        }
        #if os(macOS)
        .windowResizability(.contentSize)
        #endif
    }
}
