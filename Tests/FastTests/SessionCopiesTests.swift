import Foundation
import Testing
@testable import Fast

/// Earlier copies of the open tabs (SessionCopies): one an hour, for a day.
struct SessionCopiesTests {
    private func world(_ body: (URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try body(folder.appendingPathComponent("session.json"))
    }

    private func copies(_ file: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: SessionCopies.folder(for: file).path)) ?? []).sorted()
    }

    @Test func oneAnHourWithWhatTheFileHeldThen() throws {
        try world { file in
            let start = Date(timeIntervalSince1970: 1_000_000)
            SessionCopies.keep(file, now: start)
            #expect(copies(file).isEmpty)
            for (n, minutes) in [0, 30, 59, 61].enumerated() {
                try Data("row \(n)".utf8).write(to: file, options: .atomic)
                SessionCopies.keep(file, now: start.addingTimeInterval(Double(minutes) * 60))
            }
            #expect(copies(file) == ["session.1000000.json", "session.1003660.json"])
            let first = SessionCopies.folder(for: file).appendingPathComponent("session.1000000.json")
            #expect(try String(contentsOf: first, encoding: .utf8) == "row 0")
        }
    }

    @Test func aDayIsKeptAndOtherFilesAreLeftAlone() throws {
        try world { file in
            try Data("row".utf8).write(to: file)
            let start = Date(timeIntervalSince1970: 1_000_000)
            for hour in 0...30 { SessionCopies.keep(file, now: start.addingTimeInterval(Double(hour) * 3600)) }
            #expect(copies(file).count == 25)
            let mine = SessionCopies.folder(for: file).appendingPathComponent("notes.json")
            try Data().write(to: mine)
            SessionCopies.keep(file, now: start.addingTimeInterval(100 * 3600))
            #expect(copies(file) == ["notes.json", "session.1360000.json"])
        }
    }

    @Test func eachRowHasItsOwn() throws {
        try world { file in
            let other = file.deletingLastPathComponent().appendingPathComponent("session-\(UUID().uuidString).json")
            for url in [file, other] {
                try Data("row".utf8).write(to: url)
                SessionCopies.keep(url, now: Date(timeIntervalSince1970: 5))
            }
            #expect(copies(file).count == 2)
        }
    }

    /// The writer itself keeps one before it writes over the file.
    @Test func writingARowKeepsWhatItHeld() throws {
        let window = UUID(), file = Store.file("session-window-\(window.uuidString).json")
        let folder = SessionCopies.folder(for: file), name = file.deletingPathExtension().lastPathComponent
        let mine = { ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).filter { $0.hasPrefix(name + ".") } }
        defer {
            for entry in mine() { try? FileManager.default.removeItem(at: folder.appendingPathComponent(entry)) }
            try? FileManager.default.removeItem(at: file)
        }
        func row(_ url: String) -> Session.Shape { Session.Shape(tabs: [Session.Entry(url: url, title: "")], active: 0) }
        Session.write(now: true, window: window, whole: true, row("https://first.example/"))
        Session.settle()
        #expect(mine().isEmpty)
        Session.write(now: true, window: window, whole: true, row("https://second.example/"))
        Session.settle()
        let copy = try #require(mine().first)
        let kept = try JSONDecoder().decode(Session.Shape.self, from: Data(contentsOf: folder.appendingPathComponent(copy)))
        #expect(kept.tabs.map { $0.url } == ["https://first.example/"])
    }
}
