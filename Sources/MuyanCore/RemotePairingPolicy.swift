import Foundation

/// Pure pairing rules for the LAN phone remote.
public struct RemotePairingPolicy: Sendable {
    public static let defaultTTL: TimeInterval = 600
    public static let maxAttempts = 5
    public static let attemptWindow: TimeInterval = 60

    public static func generateCode() -> String {
        String(format: "%06d", Int.random(in: 0...999999))
    }

    public static func codeExpired(_ expiresAt: Date?, now: Date) -> Bool {
        guard let expiresAt else { return false }
        return now > expiresAt
    }

    public static func isValidCode(_ candidate: String, expected: String, expiresAt: Date?, now: Date) -> Bool {
        guard !expected.isEmpty, !codeExpired(expiresAt, now: now) else { return false }
        return candidate == expected
    }
}

/// Sliding-window limiter for failed pairing attempts (5 per 60s).
public struct PairingAttemptLimiter: Sendable {
    private var failures: [Date] = []

    public init() {}

    public mutating func prune(now: Date) {
        failures = failures.filter { now.timeIntervalSince($0) < RemotePairingPolicy.attemptWindow }
    }

    public mutating func isLimited(now: Date) -> Bool {
        prune(now: now)
        return failures.count >= RemotePairingPolicy.maxAttempts
    }

    public mutating func recordFailure(now: Date) {
        prune(now: now)
        failures.append(now)
    }
}
