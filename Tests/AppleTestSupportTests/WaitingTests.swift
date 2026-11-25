import AppleTestSupport
import Foundation
import Testing

@Suite("Waiting")
@MainActor
struct WaitingTests {
    @Test("waitUntil returns false when the condition never holds")
    func timesOut() async {
        let started = Date()
        let result = await waitUntil(timeout: 0.1) { false }
        #expect(result == false)
        #expect(Date().timeIntervalSince(started) >= 0.1)
    }

    @Test("waitUntil returns true as soon as the condition holds")
    func succeeds() async {
        var flag = false
        Task { @MainActor in flag = true }
        #expect(await waitUntil(timeout: 5) { flag })
    }

    @Test("drainMainQueue runs work already queued on the main queue")
    func drains() async {
        var ran = false
        DispatchQueue.main.async { ran = true }
        await drainMainQueue()
        #expect(ran)
    }
}

@Suite("NotificationWaiter")
@MainActor
struct NotificationWaiterTests {
    @Test("counts posts of its notification only")
    func counts() async {
        let name = Notification.Name("AppleTestSupportTests.counts")
        let waiter = NotificationWaiter(name)
        NotificationCenter.default.post(name: name, object: nil)
        NotificationCenter.default.post(name: name, object: nil)
        NotificationCenter.default.post(name: Notification.Name("AppleTestSupportTests.other"), object: nil)
        #expect(await waiter.wait(posts: 2, timeout: 5))
        #expect(waiter.count == 2)
    }

    @Test("wait returns false when too few posts arrive")
    func timesOut() async {
        let waiter = NotificationWaiter(Notification.Name("AppleTestSupportTests.never"))
        #expect(await waiter.wait(posts: 1, timeout: 0.1) == false)
    }
}
