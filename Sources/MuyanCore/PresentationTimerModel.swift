import Foundation

/// Pure timer presentation rules shared by the HUD and unit tests.
public struct PresentationTimerModel: Sendable {
    public enum Mode: String, Sendable {
        case stopwatch
        case countdown
    }

    public enum Stage: String, Sendable {
        case normal
        case orange
        case purple
        case red
    }

    /// Returns the formatted time text and warning stage.
    /// Countdown: >5 min normal, ≤5 min orange, ≤1 min purple, ≤0 red with "-mm:ss" overtime.
    /// Stopwatch: normal green unless a target is set and reached (legacy red threshold).
    public static func evaluate(elapsedSeconds: Int, targetSeconds: Int, mode: Mode) -> (text: String, stage: Stage) {
        if mode == .countdown {
            let total = targetSeconds > 0 ? targetSeconds : 600
            let remaining = total - elapsedSeconds
            let absR = abs(remaining)
            let sign = remaining < 0 ? "-" : ""
            let text = sign + String(format: "%02d:%02d", absR / 60, absR % 60)
            let stage: Stage
            if remaining <= 0 {
                stage = .red
            } else if remaining <= 60 {
                stage = .purple
            } else if remaining <= 300 {
                stage = .orange
            } else {
                stage = .normal
            }
            return (text, stage)
        }
        let text = String(format: "%02d:%02d", elapsedSeconds / 60, elapsedSeconds % 60)
        let stage: Stage = (targetSeconds > 0 && elapsedSeconds >= targetSeconds) ? .red : .normal
        return (text, stage)
    }
}
