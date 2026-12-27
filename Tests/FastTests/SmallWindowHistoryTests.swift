import Foundation
import Testing
@testable import Fast

/// A visit made in a Small Window is told apart in History (yab#1343).
struct SmallWindowHistoryTests {
    static func rows(_ diary: Diary) async -> [String: Bool] {
        await withCheckedContinuation { done in
            diary.list(before: nil) { rows in
                done.resume(returning: Dictionary(uniqueKeysWithValues: rows.map { ($0["url"] as? String ?? "", $0["small"] as? Bool ?? false) }))
            }
        }
    }

    @Test func aVisitInASmallWindowSaysSo() async throws {
        let (diary, folder) = DayThreadsTests.diary()
        defer { try? FileManager.default.removeItem(at: folder) }
        let small = URL(string: "https://small.example/a")!, tab = URL(string: "https://tab.example/b")!, both = URL(string: "https://both.example/c")!
        diary.visit(small, title: "Small", tab: UUID(), small: true)
        diary.visit(tab, title: "Tab", tab: UUID())
        diary.visit(both, title: "Both", tab: UUID(), small: true)
        diary.visit(both, title: "Both", tab: UUID())
        let said = await Self.rows(diary)
        #expect(said == [small.absoluteString: true, tab.absoluteString: false, both.absoluteString: false])
    }

    @Test func aForgottenVisitGivenBackStillSaysSo() async throws {
        let (diary, folder) = DayThreadsTests.diary()
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = URL(string: "https://small.example/a")!
        diary.visit(url, title: "Small", tab: UUID(), small: true)
        let taken = await withCheckedContinuation { done in diary.take(keys: [Diary.key(url)]) { done.resume(returning: $0) } }
        #expect(await Self.rows(diary).isEmpty)
        await withCheckedContinuation { done in diary.giveBack(taken) { done.resume() } }
        #expect(await Self.rows(diary) == [url.absoluteString: true])
    }
}
