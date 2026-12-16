import XCTest
@testable import MuyanCore

final class TimerAndPairingTests: XCTestCase {
    func testStopwatchNormalAndTargetRed() {
        let a = PresentationTimerModel.evaluate(elapsedSeconds: 65, targetSeconds: 0, mode: .stopwatch)
        XCTAssertEqual(a.text, "01:05")
        XCTAssertEqual(a.stage, .normal)
        let b = PresentationTimerModel.evaluate(elapsedSeconds: 65, targetSeconds: 60, mode: .stopwatch)
        XCTAssertEqual(b.stage, .red)
    }

    func testCountdownStagesAndOvertime() {
        let green = PresentationTimerModel.evaluate(elapsedSeconds: 0, targetSeconds: 600, mode: .countdown)
        XCTAssertEqual(green.text, "10:00")
        XCTAssertEqual(green.stage, .normal)
        let orange = PresentationTimerModel.evaluate(elapsedSeconds: 350, targetSeconds: 600, mode: .countdown)
        XCTAssertEqual(orange.text, "04:10")
        XCTAssertEqual(orange.stage, .orange)
        let purple = PresentationTimerModel.evaluate(elapsedSeconds: 545, targetSeconds: 600, mode: .countdown)
        XCTAssertEqual(purple.text, "00:55")
        XCTAssertEqual(purple.stage, .purple)
        let red = PresentationTimerModel.evaluate(elapsedSeconds: 604, targetSeconds: 600, mode: .countdown)
        XCTAssertEqual(red.text, "-00:04")
        XCTAssertEqual(red.stage, .red)
        let zero = PresentationTimerModel.evaluate(elapsedSeconds: 600, targetSeconds: 600, mode: .countdown)
        XCTAssertEqual(zero.text, "00:00")
        XCTAssertEqual(zero.stage, .red)
        let fallback = PresentationTimerModel.evaluate(elapsedSeconds: 10, targetSeconds: 0, mode: .countdown)
        XCTAssertEqual(fallback.text, "09:50")
    }

    func testPairingExpiryAndValidation() {
        let now = Date(timeIntervalSince1970: 1000)
        XCTAssertFalse(RemotePairingPolicy.codeExpired(nil, now: now))
        XCTAssertTrue(RemotePairingPolicy.codeExpired(now.addingTimeInterval(-1), now: now))
        XCTAssertTrue(RemotePairingPolicy.isValidCode("123456", expected: "123456", expiresAt: now.addingTimeInterval(60), now: now))
        XCTAssertFalse(RemotePairingPolicy.isValidCode("000000", expected: "123456", expiresAt: nil, now: now))
        XCTAssertFalse(RemotePairingPolicy.isValidCode("123456", expected: "123456", expiresAt: now.addingTimeInterval(-1), now: now))
        XCTAssertEqual(RemotePairingPolicy.generateCode().count, 6)
    }

    func testAttemptLimiterWindow() {
        var limiter = PairingAttemptLimiter()
        let t0 = Date(timeIntervalSince1970: 1000)
        for i in 0..<5 { limiter.recordFailure(now: t0.addingTimeInterval(Double(i))) }
        XCTAssertTrue(limiter.isLimited(now: t0.addingTimeInterval(10)))
        XCTAssertFalse(limiter.isLimited(now: t0.addingTimeInterval(61)))
        limiter.recordFailure(now: t0.addingTimeInterval(62))
        XCTAssertFalse(limiter.isLimited(now: t0.addingTimeInterval(63)))
    }
}
