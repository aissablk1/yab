import AppKit
import Foundation
import Testing
@testable import Fast

/// A page in a Small Window is a tab outside the row (Browser.outside). It
/// was never written down, so a crash or a quit lost it: it comes back now,
/// as a tab of the row, when the window does.
@MainActor
@Suite(.serialized)
struct SmallWindowSessionTests {
    @Test func aSmallWindowsPageComesBackAsATab() throws {
        _ = NSApplication.shared
        guard TestScreen.available else { return }
        let windowID = UUID()
        let url = URL(string: "https://small-window-session.test/page")!
        var link: LinkWindow?
        defer {
            link?.window.close()
            link?.window.contentView = nil
            Session.settle()
            try? FileManager.default.removeItem(at: Store.file("session-window-\(windowID.uuidString).json"))
            try? FileManager.default.removeItem(at: Store.file("small-windows-\(windowID.uuidString).json"))
        }
        let browser = Browser(windowID: windowID)
        defer { browser.letGo() }
        let tab = browser.blankTab()
        browser.prepare(tab)
        tab.restore(url: url, title: "Small")
        browser.outside.append(tab)
        LinkWindow.present(tab, for: browser)
        link = LinkWindow.owning(page: tab.page)
        try #require(link != nil)
        link?.window.setFrameOrigin(NSPoint(x: -30000, y: 0))
        #expect(!browser.tabs.contains { $0 === tab })
        // As the app is left: every row written, as a quit or the 1.2 s
        // debounce before a crash would have.
        browser.flushSession()

        let reopened = Browser(windowID: windowID)
        defer { reopened.letGo() }
        #expect(reopened.tabs.contains { ($0.pending ?? $0.address) == url })
    }

    @Test func aClosedSmallWindowDoesNotComeBack() throws {
        _ = NSApplication.shared
        guard TestScreen.available else { return }
        let windowID = UUID()
        let url = URL(string: "https://small-window-closed.test/page")!
        defer {
            Session.settle()
            try? FileManager.default.removeItem(at: Store.file("session-window-\(windowID.uuidString).json"))
            try? FileManager.default.removeItem(at: Store.file("small-windows-\(windowID.uuidString).json"))
        }
        let browser = Browser(windowID: windowID)
        defer { browser.letGo() }
        let tab = browser.blankTab()
        browser.prepare(tab)
        tab.restore(url: url, title: "Closed")
        browser.outside.append(tab)
        LinkWindow.present(tab, for: browser)
        let link = try #require(LinkWindow.owning(page: tab.page))
        link.window.setFrameOrigin(NSPoint(x: -30000, y: 0))
        link.window.close()
        link.window.contentView = nil
        browser.flushSession()

        let reopened = Browser(windowID: windowID)
        defer { reopened.letGo() }
        #expect(!reopened.tabs.contains { ($0.pending ?? $0.address) == url })
    }
}
