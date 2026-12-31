import Testing
@testable import Fast

@MainActor
@Suite(.serialized)
struct KeepFolderFromMenuTests {
    /// Keep Folder in a folder of today's menu keeps it whole, with the
    /// folders in it, after the tabs already kept.
    @Test func keepFolderKeepsATodayFolderWholeAtTheEndOfTheKept() throws {
        let w = NestedFoldersBrowserTests.world()
        defer { w.done() }
        let b = w.browser
        b.takeOwnFolders()
        b.move(w.an, before: nil)
        b.folderBook.refresh()
        #expect(w.an.today && w.seo.today && w.comp.today)
        let keptBefore = b.tabs.filter(\.kept)
        // Also a command in the command field, with every menu command on,
        // for the outer folder only.
        let before = b.prefs.menuCommands
        b.prefs.menuCommands = true
        defer { b.prefs.menuCommands = before }
        let offered = MenuCommands.targets(in: b).filter { $0.operation == .keepFolder }
        #expect(offered.count == 1)

        b.keepFolder(w.an)
        b.folderBook.refresh()

        #expect(!w.an.today && !w.seo.today && !w.comp.today)
        #expect(b.tabs(in: w.an).count == 6 && b.tabs(in: w.an).allSatisfy(\.kept))
        #expect(w.seo.parent === w.an && w.comp.parent === w.seo)
        let kept = b.tabs.filter(\.kept)
        #expect(!MenuCommands.targets(in: b).contains { $0.operation == .keepFolder })
        #expect(Array(kept.prefix(keptBefore.count)).map(\.id) == keptBefore.map(\.id))
    }
}
