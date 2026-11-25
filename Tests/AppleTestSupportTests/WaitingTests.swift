import AppleTestSupport
import Foundation
import Testing

@Suite("Waiting")
@MainActor
struct WaitingTests {
    @Test("waitUntil returns false when the condition never holds")
    func timesOut() async {
        let clock = ContinuousClock()
        var result = true
        let elapsed = await clock.measure { result = await waitUntil(timeout: 0.1) { false } }
        #expect(result == false)
        #expect(elapsed >= .milliseconds(100))
    }

    @Test("waitUntil in a cancelled task returns long before its timeout")
    func cancelledReturnsEarly() async {
        let clock = ContinuousClock()
        let task = Task { @MainActor in
            await clock.measure { _ = await waitUntil(timeout: 30) { false } }
        }
        task.cancel()
        #expect(await task.value < .seconds(5))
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

    @Test("ignores posts from other objects")
    func filtersByObject() async {
        let name = Notification.Name("AppleTestSupportTests.object")
        let a = NSObject(), b = NSObject()
        let waiter = NotificationWaiter(name, object: a)
        NotificationCenter.default.post(name: name, object: b)
        NotificationCenter.default.post(name: name, object: a)
        #expect(await waiter.wait(posts: 1, timeout: 5))
        #expect(waiter.count == 1)
    }

    @Test("wait returns false when too few posts arrive")
    func timesOut() async {
        let waiter = NotificationWaiter(Notification.Name("AppleTestSupportTests.never"))
        #expect(await waiter.wait(posts: 1, timeout: 0.1) == false)
    }
}
