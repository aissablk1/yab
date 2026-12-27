import AppKit
import Testing
import WebKit
@testable import Fast

/// A page an agent opens as a phone or a tablet (`open`'s device): laid out
/// at that size in the room off screen, in its user agent, and back to the
/// room's own size without one (yab#1348).
@MainActor
@Suite(.serialized)
struct AgentDeviceTests {
    @Test func aDeviceIsAPresetOrASize() {
        #expect(DeviceMode.asked("iphone 16")?.width == 393)
        #expect(DeviceMode.asked("iPhone 16")?.userAgent == DeviceMode.iPhone)
        #expect(DeviceMode.asked("iPad Pro 13")?.width == 1032)
        #expect(DeviceMode.asked("390x844") == DeviceMode(name: DeviceMode.responsive, width: 390, height: 844))
        #expect(DeviceMode.asked("390 × 844")?.height == 844)
        for words in ["", "phone", "390", "10x10", "390x99999", "-390x844", "390x844x2"] {
            #expect(DeviceMode.asked(words) == nil, "\(words)")
        }
    }

    @Test func thePageIsLaidOutAtTheDevicesWidth() async throws {
        _ = NSApplication.shared
        let tab = Tab(bench: true, factory: .webKitOnly)
        defer { Bench.shared.rest(tab); tab.close() }
        let web = try #require(tab.page.webKit)
        web.loadHTMLString("<!doctype html><meta name=viewport content='width=device-width'><p>Hi", baseURL: nil)
        func width() async -> Int? { (try? await web.callAsyncJavaScript("return innerWidth", contentWorld: .page)) as? Int }
        func reaches(_ wanted: Int) async -> Bool {
            for _ in 0..<100 {
                if await width() == wanted { return true }
                try? await Task.sleep(for: .milliseconds(50))
            }
            return false
        }

        Bench.shared.house(tab)
        #expect(await reaches(1280))

        let phone = try #require(DeviceMode.asked("iPhone 16"))
        tab.setDevice(phone, remember: false)
        Bench.shared.house(tab)
        #expect(await reaches(393))
        #expect(web.frame.size == CGSize(width: 393, height: 852))
        #expect(web.customUserAgent == DeviceMode.iPhone)

        tab.setDevice(nil, remember: false)
        Bench.shared.house(tab)
        #expect(await reaches(1280))
        #expect((web.customUserAgent ?? "").isEmpty)
    }

    @Test func openSaysWhatItTakesAndAsksNothingOfYab() {
        let got = Mcp.call("open", ["url": "https://example.com/", "device": "toaster"])
        #expect(got["isError"] as? Bool == true)
        #expect(McpToolsTests.text(got).contains("iPhone 16"))
    }
}
