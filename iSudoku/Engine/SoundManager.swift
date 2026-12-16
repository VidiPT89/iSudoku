import Foundation
#if os(macOS)
import AppKit
#else
import AudioToolbox
import UIKit
#endif

/// Sound feedback for digit entry / conflict / hint / win.
///
/// The project ships no custom audio assets, so each platform uses its built-in UI sounds:
/// AudioToolbox system sound IDs on iOS (which respect the silent switch) and the named
/// system sounds from /System/Library/Sounds on macOS, where the iOS IDs do not exist.
/// If real sound design assets are added later (e.g. iSudoku/Sounds/*.caf), swap this for
/// AVAudioPlayer — the call sites in GameView would not need to change.
enum SoundManager {
    /// UserDefaults key of the on/off preference (default on), shared with the toggle's @AppStorage.
    static let enabledKey = "isudoku-sound"
    static var isEnabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

    private enum Effect {
        case digitEnter, conflict, hint, win

        #if os(macOS)
        var name: NSSound.Name {
            switch self {
            case .digitEnter: return "Tink"
            case .conflict: return "Basso"
            case .hint: return "Pop"
            case .win: return "Glass"
            }
        }
        #else
        var id: SystemSoundID {
            switch self {
            case .digitEnter: return 1104 // "Tock" — short, unobtrusive tap
            case .conflict: return 1053   // low negative buzz
            case .hint: return 1111       // short positive click
            case .win: return 1025        // more elaborate multi-tone sound
            }
        }
        #endif
    }

    static func digitEnter() { play(.digitEnter); Haptics.tap() }
    static func conflict() { play(.conflict); Haptics.notify(success: false) }
    static func hint() { play(.hint); Haptics.tap() }
    static func win() { play(.win); Haptics.notify(success: true) }

    private static func play(_ effect: Effect) {
        guard isEnabled else { return }
        #if os(macOS)
        guard let sound = NSSound(named: effect.name) else { return }
        sound.stop()
        sound.play()
        #else
        AudioServicesPlaySystemSound(effect.id)
        #endif
    }
}

/// Vibration that goes with the sounds on iPhone, with its own on/off preference. No-op elsewhere.
enum Haptics {
    static let enabledKey = "isudoku-haptics"

    #if os(iOS)
    static var isSupported: Bool { UIDevice.current.userInterfaceIdiom == .phone }
    private static var isEnabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

    static func tap() {
        guard isEnabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func notify(success: Bool) {
        guard isEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(success ? .success : .error)
    }
    #else
    static let isSupported = false
    static func tap() {}
    static func notify(success: Bool) {}
    #endif
}
