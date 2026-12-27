import JavaScriptCore
import Testing
@testable import Fast

/// tabs.query asked many times at once (extension-shims.js, askOnce): WebKit
/// is asked once for what is under way and once for everything that came
/// meanwhile, and nobody gets an answer from before their call.
@MainActor
struct ExtensionTabsQueryTests {
    private func shim() throws -> JSContext {
        let context = try #require(JSContext())
        context.evaluateScript("""
        var asked = [], results = {}, open = 1;
        var chrome = { windows: {}, tabs: { query: (spec) => new Promise((resolve, reject) => {
          asked.push({ spec, reject, answer: () => resolve(Array.from({ length: open }, (_, i) => ({ id: i + 1, groupId: i % 2 }))) });
        }) } };
        const put = (target, name, value) => { target[name] = value; };
        const isTab = (t) => t && typeof t === "object" && typeof t.id === "number";
        const mend = () => null;
        const withLastError = (e, callback) => callback();
        """)
        let script = ExtensionShims.script
        let start = try #require(script.range(of: "    const tabsIn = (value) =>"))
        let end = try #require(script.range(of: "    // Listeners given a tab:", range: start.upperBound..<script.endIndex))
        context.evaluateScript(String(script[start.lowerBound..<end.lowerBound]))
        try #require(context.exception == nil)
        return context
    }

    @Test func twentyCallsAtOnceAskTwice() throws {
        let c = try shim()
        c.evaluateScript("for (let i = 0; i < 20; i++) chrome.tabs.query({}).then((t) => { results[i] = t.length; });")
        #expect(c.evaluateScript("asked.length")?.toInt32() == 1)
        // A tab opened after the calls that wait: the first answer is from
        // before it, theirs is not.
        c.evaluateScript("asked[0].answer(); open = 2;")
        #expect(c.evaluateScript("asked.length")?.toInt32() == 2)
        c.evaluateScript("asked[1].answer();")
        #expect(c.evaluateScript("Object.keys(results).length")?.toInt32() == 20)
        #expect(c.evaluateScript("results[0]")?.toInt32() == 1)
        #expect(c.evaluateScript("results[19]")?.toInt32() == 2)
        // All answered: the next call asks anew.
        c.evaluateScript("chrome.tabs.query({});")
        #expect(c.evaluateScript("asked.length")?.toInt32() == 3)
    }

    @Test func aCallMadeWhileTheSharedOneRunsWaitsForTheNext() throws {
        let c = try shim()
        c.evaluateScript("chrome.tabs.query({}); chrome.tabs.query({});")
        c.evaluateScript("asked[0].answer();")
        c.evaluateScript("chrome.tabs.query({}).then((t) => { results.late = t.length; });")
        c.evaluateScript("asked[1].answer(); open = 3;")
        #expect(c.evaluateScript("results.late === undefined")?.toBool() == true)
        c.evaluateScript("asked[2].answer();")
        #expect(c.evaluateScript("results.late")?.toInt32() == 3)
    }

    @Test func otherQuestionsAreNotHeldAndEachCallerHasItsOwnTabs() throws {
        let c = try shim()
        c.evaluateScript("""
        open = 4;
        chrome.tabs.query({}); chrome.tabs.query({ active: true });
        chrome.tabs.query({}).then((t) => { t[0].id = 99; results.a = t; });
        chrome.tabs.query({ groupId: 1 }).then((t) => { results.b = t; });
        """)
        #expect(c.evaluateScript("asked.length")?.toInt32() == 2)
        c.evaluateScript("asked[0].answer();")
        c.evaluateScript("asked[2].answer();")
        #expect(c.evaluateScript("results.a.length")?.toInt32() == 4)
        #expect(c.evaluateScript("JSON.stringify(results.b.map((t) => t.id))")?.toString() == "[2,4]")
    }

    @Test func aRefusalReachesItsCallerAndHoldsNobody() throws {
        let c = try shim()
        c.evaluateScript("""
        chrome.tabs.query({}).catch((e) => { results.refused = e; });
        chrome.tabs.query({}, (t) => { results.after = t.length; });
        """)
        c.evaluateScript("asked[0].reject('no');")
        c.evaluateScript("asked[1].answer();")
        #expect(c.evaluateScript("results.refused")?.toString() == "no")
        #expect(c.evaluateScript("results.after")?.toInt32() == 1)
    }
}
