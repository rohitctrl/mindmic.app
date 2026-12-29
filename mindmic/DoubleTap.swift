import Foundation

/// Notices when a key is tapped and then pressed again right away. Using the key for a shortcut in between does not count.
struct DoubleTap {
    static let settingKey = "HotkeyNeedsDoubleTap"
    /// A longer press is not a tap.
    static let longestTap: TimeInterval = 0.3
    /// The second press has to come this soon after the first one is let go.
    static let longestPause: TimeInterval = 0.35

    private var pressedAt: Date?
    private var tappedAt: Date?

    /// Whether this press completes a double tap.
    mutating func press(at now: Date) -> Bool {
        defer { tappedAt = nil }
        if let tappedAt, now.timeIntervalSince(tappedAt) <= Self.longestPause {
            pressedAt = nil
            return true
        }
        pressedAt = now
        return false
    }

    mutating func release(at now: Date) {
        if let pressedAt, now.timeIntervalSince(pressedAt) <= Self.longestTap { tappedAt = now }
        pressedAt = nil
    }

    /// Another key was pressed, so this was a shortcut and no tap.
    mutating func reset() {
        pressedAt = nil
        tappedAt = nil
    }
}
