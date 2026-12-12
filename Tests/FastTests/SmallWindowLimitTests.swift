import Testing
@testable import Fast

/// Small Windows had no limit (LinkWindow.open): past `most`, the oldest
/// goes into the tabs rather than adding windows without end.
struct SmallWindowLimitTests {
    @Test func theOldestBeyondTheLimitGo() {
        #expect(LinkWindow.overflow(Array(0..<25), most: 19) == [0, 1, 2, 3, 4, 5])
        #expect(LinkWindow.overflow(Array(0..<5), most: 19).isEmpty)
        #expect(LinkWindow.most > 0)
    }
}
