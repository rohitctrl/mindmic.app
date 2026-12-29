import SwiftUI
import AppKit

class WindowManager {
    static let shared = WindowManager()

    /// The smallest page, without the title bar. It has to fit a screen of 1280 by 720.
    static let smallestPage = NSSize(width: 940, height: 620)
    static let smallestOnboarding = NSSize(width: 880, height: 620)
    static let titleBarHeight: CGFloat = 66
    
    private init() {
        // An empty toolbar would lie over the page as a grey bar in full screen.
        for (name, isVisible) in [(NSWindow.willEnterFullScreenNotification, false), (NSWindow.willExitFullScreenNotification, true)] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { notification in
                guard let toolbar = (notification.object as? NSWindow)?.toolbar, toolbar.identifier == Self.toolbarIdentifier else { return }
                toolbar.isVisible = isVisible
            }
        }
    }

    private static let toolbarIdentifier = NSToolbar.Identifier("MindmicMainToolbar")
    
    func configureWindow(_ window: NSWindow) {
        let requiredStyleMask: NSWindow.StyleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.styleMask.formUnion(requiredStyleMask)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.backgroundColor = Ink.Shades.paper.nsColor
        addToolbar(to: window)
        window.isReleasedWhenClosed = false
        window.title = "Mindmic"
        window.collectionBehavior = [.fullScreenPrimary]
        window.level = .normal
        window.isOpaque = true
        window.isMovableByWindowBackground = false
        window.minSize = NSSize(width: 0, height: 0)
        window.orderFrontRegardless()
    }
    
    /// With a toolbar the title bar is tall enough to put the window buttons in line with the sidebar.
    private func addToolbar(to window: NSWindow) {
        if window.toolbar == nil {
            let toolbar = NSToolbar(identifier: Self.toolbarIdentifier)
            toolbar.allowsUserCustomization = false
            window.toolbar = toolbar
        }
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .none
    }
    
    func configureOnboardingPanel(_ window: NSWindow) {
        let requiredStyleMask: NSWindow.StyleMask = [.titled, .fullSizeContentView, .resizable]
        window.styleMask.formUnion(requiredStyleMask)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.level = .normal
        window.backgroundColor = Ink.Shades.paper.nsColor
        addToolbar(to: window)
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.title = "Mindmic Onboarding"
        window.isOpaque = true
        window.minSize = NSSize(width: 900, height: Self.smallestOnboarding.height + Self.titleBarHeight)
        window.makeKeyAndOrderFront(nil)
    }
    
    func createMainWindow(contentView: NSView) -> NSWindow {
        let defaultSize = NSSize(width: 940, height: 780)
        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1200, height: 800)
        let xPosition = (screenFrame.width - defaultSize.width) / 2 + screenFrame.minX
        let yPosition = (screenFrame.height - defaultSize.height) / 2 + screenFrame.minY
        
        let window = NSWindow(
            contentRect: NSRect(x: xPosition, y: yPosition, width: defaultSize.width, height: defaultSize.height),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        
        configureWindow(window)
        window.contentView = contentView
        
        let delegate = WindowStateDelegate()
        window.delegate = delegate
        
        return window
    }
}

class WindowStateDelegate: NSObject, NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        window.orderOut(nil)
    }
    
    func windowDidBecomeKey(_ notification: Notification) {
        guard let _ = notification.object as? NSWindow else { return }
        NSApp.activate(ignoringOtherApps: true)
    }
} 
