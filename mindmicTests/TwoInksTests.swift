import SwiftUI
import Testing
@testable import mindmic

@Suite("Drawing paths")
struct SVGPathTests {
    private func bounds(_ data: String) -> CGRect { SVGPath.path(data).boundingRect }

    private func expect(_ rect: CGRect, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, within: CGFloat = 0.05, _ location: SourceLocation = #_sourceLocation) {
        let close = abs(rect.minX - x) < within && abs(rect.minY - y) < within && abs(rect.width - width) < within && abs(rect.height - height) < within
        #expect(close, "got \(rect)", sourceLocation: location)
    }

    @Test func straightLinesKeepTheirCorners() {
        expect(bounds("M3 4h14v10H3z"), 3, 4, 14, 10)
    }

    @Test func relativeAndAbsoluteCommandsAgree() {
        expect(bounds("M2 2l4 0 0 4z"), 2, 2, 4, 4)
        #expect(bounds("M2 2l4 0 0 4z") == bounds("M2 2L6 2L6 6Z"))
    }

    @Test func numbersMayRunTogether() {
        expect(bounds("M10 11.5l3.5-4.5"), 10, 7, 3.5, 4.5)
        expect(bounds("M1 1l.5.5"), 1, 1, 0.5, 0.5)
    }

    @Test func extraPointsAfterMoveAreLines() {
        expect(bounds("M0 0 10 0 10 5"), 0, 0, 10, 5)
    }

    @Test func halfCircleArcBulgesTheRightWay() {
        expect(bounds("M2 10a8 8 0 0 1 16 0"), 2, 2, 16, 8)
        expect(bounds("M2 10a8 8 0 0 0 16 0"), 2, 10, 16, 8)
    }

    @Test func fullCircleFromTwoArcs() {
        expect(bounds("M3 8.5a5.5 5.5 0 1 0 11 0a5.5 5.5 0 1 0-11 0z"), 3, 3, 11, 11)
    }

    @Test func arcTooSmallForItsEndpointsGrows() {
        expect(bounds("M0 0a1 1 0 0 1 10 0"), 0, -5, 10, 5)
    }

    @Test func smoothCurveMirrorsThePreviousHandle() {
        let smooth = SVGPath.path("M0 0C0 10 10 10 10 0S20-10 20 0")
        let spelledOut = SVGPath.path("M0 0C0 10 10 10 10 0C10-10 20-10 20 0")
        #expect(!smooth.isEmpty)
        #expect(smooth.boundingRect == spelledOut.boundingRect)
    }

    @Test func closingReturnsToTheStart() {
        // After z the pen is back at 2,2, so the next relative line starts there.
        expect(bounds("M2 2h4v4zl-2 0"), 0, 2, 6, 4)
    }
}

@Suite("Icons")
struct InkIconTests {
    @Test(arguments: InkIcon.allCases)
    func staysOnItsGrid(_ icon: InkIcon) {
        let box = icon.outline(lineWidth: 2).boundingRect
        #expect(!box.isEmpty)
        #expect(box.minX > -1.5 && box.minY > -1.5 && box.maxX < 21.5 && box.maxY < 21.5, "\(icon) covers \(box)")
    }
}

@Suite("Ratings as dots")
struct InkRatingTests {
    @Test func fullHalfAndEmptyDots() {
        #expect(InkRating.fills(for: 10) == [1, 1, 1, 1, 1])
        #expect(InkRating.fills(for: 5) == [1, 1, 0.5, 0, 0])
        #expect(InkRating.fills(for: 0) == [0, 0, 0, 0, 0])
    }

    @Test func nearlyFullCountsAsFull() {
        #expect(InkRating.fills(for: 9.95).last == 1)
    }

    @Test func staysInRangeForOddScores() {
        #expect(InkRating.fills(for: 14) == [1, 1, 1, 1, 1])
        #expect(InkRating.fills(for: -3) == [0, 0, 0, 0, 0])
    }
}

@Suite("Shortcuts as key caps")
struct InkKeysTests {
    @Test func oneCapPerModifier() {
        #expect(InkKeys.caps(in: "⌥⇧V") == ["⌥", "⇧", "V"])
        #expect(InkKeys.caps(in: "⌃⌥⇧⌘F12") == ["⌃", "⌥", "⇧", "⌘", "F12"])
    }

    @Test func namesOfKeysStayTogether() {
        #expect(InkKeys.caps(in: "⌥Space") == ["⌥", "Space"])
        #expect(InkKeys.caps(in: "F5") == ["F5"])
        #expect(InkKeys.caps(in: "⌘0\u{20e3}") == ["⌘", "0\u{20e3}"])
    }

    @Test func nothingGivesNoCaps() {
        #expect(InkKeys.caps(in: "").isEmpty)
    }
}

@Suite("Long names as large titles")
struct InkTitleSplitTests {
    /// Every character counts as ten points wide.
    private func split(_ name: String, in width: CGFloat) -> [String] {
        InkTitle.split(name, width: width) { CGFloat($0.count) * 10 }
    }

    @Test func breaksAfterADashOrSpace() {
        #expect(split("site-walk-thursday.m4a", in: 140) == ["site-walk-", "thursday.m4a"])
        #expect(split("Voice memo from Dana.wav", in: 120) == ["Voice memo", "from", "Dana.wav"])
    }

    @Test func keepsAShortNameOnOneLine() {
        #expect(split("memo.wav", in: 140) == ["memo.wav"])
    }

    @Test func breaksInsideAWordThatIsTooWide() {
        #expect(split("abcdefghij.wav", in: 60) == ["abcdef", "ghij.w", "av"])
    }

    @Test func nothingIsLost() {
        let name = "Recording_2026-12-23_at_10.32.11_AM_second_floor.m4a"
        #expect(split(name, in: 90).joined() == name)
    }
}

@Suite("Flowing rows")
struct InkFlowTests {
    private func rows(_ widths: [CGFloat], in width: CGFloat) -> [CGPoint] {
        InkFlow.rows(of: widths.map { CGSize(width: $0, height: 40) }, width: width, spacing: 10).map(\.origin)
    }

    @Test func startsANewRowWhenOneIsFull() {
        #expect(rows([50, 40, 30], in: 100) == [CGPoint(x: 0, y: 0), CGPoint(x: 60, y: 0), CGPoint(x: 0, y: 50)])
    }

    @Test func somethingWiderThanTheRowIsNarrowed() {
        let places = InkFlow.rows(of: [CGSize(width: 30, height: 40), CGSize(width: 500, height: 40), CGSize(width: 30, height: 40)], width: 200, spacing: 10)
        #expect(places.map(\.origin.y) == [0, 50, 100])
        #expect(places[1].width == 200)
    }
}

@Suite("Dragging rows into another order")
struct InkReorderTests {
    @Test func aRowMovesOnOnceItIsHalfwayOverTheNext() {
        #expect(InkReorder.target(from: 1, distance: 35, rowHeight: 72, count: 4) == 1)
        #expect(InkReorder.target(from: 1, distance: 37, rowHeight: 72, count: 4) == 2)
        #expect(InkReorder.target(from: 1, distance: -37, rowHeight: 72, count: 4) == 0)
    }

    @Test func aRowNeverLeavesTheList() {
        #expect(InkReorder.target(from: 1, distance: 900, rowHeight: 72, count: 4) == 3)
        #expect(InkReorder.target(from: 1, distance: -900, rowHeight: 72, count: 4) == 0)
    }

    @Test func theRowsInBetweenMakeRoom() {
        #expect((0..<4).map { InkReorder.shift(of: $0, from: 0, to: 2) } == [0, -1, -1, 0])
        #expect((0..<4).map { InkReorder.shift(of: $0, from: 3, to: 1) } == [0, 1, 1, 0])
    }

    @Test(arguments: 0..<4, 0..<4)
    func whatIsDroppedIsWhatWasShown(from: Int, to: Int) {
        let places = (0..<4).map { $0 == from ? to : $0 + InkReorder.shift(of: $0, from: from, to: to) }
        var list = Array(0..<4)
        list.move(fromOffsets: IndexSet(integer: from), toOffset: InkReorder.offset(from: from, to: to))
        #expect(list == (0..<4).sorted { places[$0] < places[$1] })
        #expect(list[to] == from)
    }
}

@Suite("Colours can be read")
struct InkContrastTests {
    private func luminance(_ hex: UInt32) -> Double {
        func channel(_ shift: UInt32) -> Double {
            let value = Double((hex >> shift) & 0xff) / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
    }

    private func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        let pair = [luminance(a), luminance(b)].sorted()
        return (pair[1] + 0.05) / (pair[0] + 0.05)
    }

    @Test func textOnItsBackground() {
        let pairs: [(String, Ink.Shade, Ink.Shade)] = [
            ("ink on paper", Ink.Shades.ink, Ink.Shades.paper),
            ("soft ink on paper", Ink.Shades.soft, Ink.Shades.paper),
            ("placeholder on paper", Ink.Shades.placeholder, Ink.Shades.paper),
            ("text on pink", Ink.Shades.onPink, Ink.Shades.pink),
            ("text on an ink button", Ink.Shades.onInk, Ink.Shades.ink),
        ]
        for (name, text, background) in pairs {
            #expect(contrast(text.light, background.light) >= 4.5, "\(name), light: \(contrast(text.light, background.light))")
            #expect(contrast(text.dark, background.dark) >= 4.5, "\(name), dark: \(contrast(text.dark, background.dark))")
        }
    }

    @Test func symbolsOnGreen() {
        #expect(contrast(Ink.Shades.onGreen.light, Ink.Shades.green.light) >= 3)
        #expect(contrast(Ink.Shades.onGreen.dark, Ink.Shades.green.dark) >= 3)
    }
}

struct PromptIconTests {
    @Test func everyPromptIconHasAPictureOfItsOwn() {
        let pictures = Dictionary(grouping: PromptIcon.allCases, by: \.ink)
        #expect(pictures.values.filter { $0.count > 1 }.isEmpty)
    }
}

/// Screen coordinates, counted from the lower left corner. The menu bar and the Dock are already taken off.
@Suite("Where the menus of the recorder open")
struct RecorderMenuTests {
    private let screen = CGRect(x: 0, y: 70, width: 1440, height: 800)
    private let menu = CGSize(width: 200, height: 186)

    @Test("Above the recorder when the Dock is right below it")
    func above() {
        let recorder = CGRect(x: 628, y: 94, width: 188, height: 44)
        let button = CGRect(x: 628, y: 98, width: 42, height: 40)
        #expect(RecorderMenuPlace.origin(of: menu, button: button, recorder: recorder, screen: screen) == CGPoint(x: 549, y: 144))
    }

    @Test("Below the notch")
    func below() {
        let recorder = CGRect(x: 540, y: 862, width: 360, height: 38)
        let button = CGRect(x: 550, y: 862, width: 34, height: 38)
        #expect(RecorderMenuPlace.origin(of: menu, button: button, recorder: recorder, screen: screen) == CGPoint(x: 467, y: 670))
    }

    @Test("Moves in from the edge of the screen")
    func edges() {
        let left = CGRect(x: 4, y: 400, width: 188, height: 44)
        #expect(RecorderMenuPlace.origin(of: menu, button: CGRect(x: 4, y: 404, width: 42, height: 40), recorder: left, screen: screen).x == 8)
        let right = CGRect(x: 1250, y: 400, width: 188, height: 44)
        #expect(RecorderMenuPlace.origin(of: menu, button: CGRect(x: 1392, y: 404, width: 42, height: 40), recorder: right, screen: screen).x == 1232)
    }

    @Test("On a second screen to the left")
    func secondScreen() {
        let second = CGRect(x: -1920, y: -200, width: 1920, height: 1055)
        let recorder = CGRect(x: -1054, y: -176, width: 188, height: 44)
        let button = CGRect(x: -1054, y: -172, width: 42, height: 40)
        #expect(RecorderMenuPlace.origin(of: menu, button: button, recorder: recorder, screen: second) == CGPoint(x: -1133, y: -126))
    }

    @Test("Stays on the screen when there is room on neither side")
    func tooHigh() {
        let recorder = CGRect(x: 628, y: 450, width: 188, height: 44)
        let button = CGRect(x: 628, y: 454, width: 42, height: 40)
        let origin = RecorderMenuPlace.origin(of: CGSize(width: 200, height: 500), button: button, recorder: recorder, screen: screen)
        #expect(origin.y == 370)
    }
}

@Suite("How much room text takes")
struct TextRoomTests {
    @Test("One line is as high as a line")
    func oneLine() {
        #expect(InkFont.room(for: "Short text.", size: 14, line: 20, width: 300).height == 20)
    }

    @Test("An empty text still takes one line")
    func empty() {
        #expect(InkFont.room(for: "", size: 14, line: 20, width: 300).height == 20)
    }

    @Test("Long text wraps and stays inside the width")
    func wraps() {
        let text = String(repeating: "Remind me to call the paper supplier. ", count: 6)
        let room = InkFont.room(for: text, size: 14, line: 20, width: 300)
        #expect(room.height >= 60)
        #expect(room.height.truncatingRemainder(dividingBy: 20) == 0)
        #expect(room.width <= 300)
    }

    @Test("Line breaks count, also one at the very end")
    func lineBreaks() {
        #expect(InkFont.room(for: "One\nTwo\nThree", size: 14, line: 20, width: 300).height == 60)
        #expect(InkFont.room(for: "One\n", size: 14, line: 20, width: 300).height == 40)
    }
}

@MainActor
@Suite("Colours near the top of a window")
struct TitleBarTests {
    /// A sheet that sits under the title bar, on red, as pixels.
    private func picture() throws -> NSBitmapImageRep {
        let sheet = InkSheet("Title", width: 400) {
            InkButton("Save", size: .medium) {}
        } content: {
            Color.clear.frame(height: 100)
        }
        let view = ZStack(alignment: .top) {
            Color(nsColor: NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
            sheet.padding(.top, 20)
        }
        .ignoresSafeArea()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 300), styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .aqua)
        let host = NSHostingView(rootView: view)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        #expect(host.safeAreaInsets.top > 20)
        let picture = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: picture)
        return picture
    }

    @Test func aSheetStaysInsideItsBorder() throws {
        let picture = try picture()
        let scale = CGFloat(picture.pixelsWide) / 440
        // Above the title, and above the button on the right.
        for x in [100, 370] as [CGFloat] {
            let colour = try #require(picture.colorAt(x: Int(x * scale), y: Int(10 * scale))?.usingColorSpace(.sRGB))
            #expect(colour.redComponent > 0.8 && colour.greenComponent < 0.35, "at \(x): \(colour)")
        }
        // Between the border of the sheet and the button is only paper.
        let gap = try #require(picture.colorAt(x: Int(370 * scale), y: Int(29 * scale))?.usingColorSpace(.sRGB))
        #expect(gap.redComponent > 0.8 && gap.greenComponent > 0.8, "\(gap)")
    }

    /// The page below the message scrolls, and must not take clicks meant for the buttons above it.
    @Test func theLicenseButtonsTakeClicks() throws {
        var clicks = 0
        let view = VStack(spacing: 0) {
            TrialMessageView(message: "You have 7 days left in your trial", type: .info) { clicks += 1 }
            ScrollView { Color.clear.frame(height: 2000) }
        }
        .ignoresSafeArea(.container, edges: .top)
        let window = NSWindow(contentRect: NSRect(x: -5000, y: -5000, width: 740, height: 400), styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        window.alphaValue = 0
        let host = NSHostingView(rootView: view)
        window.contentView = host
        // The same title bar as the main window. This also shows the window, which has to stay invisible.
        WindowManager.shared.configureWindow(window)
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        #expect(host.safeAreaInsets.top > 60)

        // Enter License sits left of Buy License, in the middle of the bar.
        for y in [20, 32, 44] as [CGFloat] {
            let before = clicks
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = try #require(NSEvent.mouseEvent(
                    with: type, location: NSPoint(x: 525, y: window.frame.height - y), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                    eventNumber: 1, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0
                ))
                NSApp.postEvent(event, atStart: false)
            }
            let end = Date().addingTimeInterval(0.3)
            while let event = NSApp.nextEvent(matching: .any, until: end, inMode: .default, dequeue: true) { NSApp.sendEvent(event) }
            #expect(clicks == before + 1, "a click \(y) points below the top edge")
        }
    }
}
