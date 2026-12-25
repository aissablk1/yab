import Foundation
import Testing
import YabStore
@testable import Fast

@MainActor struct HistoryFlushAtQuitTests {
    /// A visit made just before quitting waits 1.5 seconds to be written.
    /// The way out writes it at once, so it is on disk when the app is gone.
    @Test func aVisitMadeJustBeforeQuittingIsOnDisk() {
        let space = UUID()
        let file = Store.file("history-" + space.uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: file) }
        let history = History.profile(space)
        let url = URL(string: "https://flush.example/just-before-quit")!
        history.record(url, title: "Just before quit")
        #expect(history.remembers(History.key(for: url)))

        History.flushAll()

        // Read the file the way the next launch will, without waiting.
        #expect(History(file: file).remembers(History.key(for: url)))
    }
}
