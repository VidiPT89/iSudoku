import SwiftUI

/// Reads a message aloud when VoiceOver is on; hints and toasts appear away from the focus.
enum Announcer {
    static func say(_ message: String) {
        #if os(iOS)
        UIAccessibility.post(notification: .announcement, argument: message)
        #else
        NSAccessibility.post(
            element: NSApp as Any, notification: .announcementRequested,
            userInfo: [.announcement: message, .priority: NSAccessibilityPriorityLevel.high.rawValue]
        )
        #endif
    }
}
