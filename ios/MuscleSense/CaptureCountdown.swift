import Foundation

/// Only a fresh, recognized frame can advance the countdown. Both clocks
/// must advance: a stalled renderer or a jump in source timestamps resets it.
nonisolated struct CaptureCountdown: Sendable {
    enum Phase: Equatable, Sendable {
        case guidance(String), steady, counting(Int), ready
    }
    private(set) var phase = Phase.guidance("请保持单人入镜")
    private var first: (frame: Double, delivery: Double)?
    private var previous: (frame: Double, delivery: Double)?

    mutating func observe(hint:String?,frame:Double,now:Double) {
        guard frame.isFinite,now.isFinite else { loseTracking();return }
        if let previous, frame <= previous.frame || frame-previous.frame > 0.5 ||
            now < previous.delivery || now-previous.delivery > 0.5 {
            loseTracking()
        }
        previous=(frame,now)
        if let hint {
            first=nil
            phase = .guidance(hint)
            return
        }
        guard let first else {
            first = previous
            phase = .steady
            return
        }
        let elapsed = min(frame-first.frame,now-first.delivery)
        switch elapsed {
        case ..<0.6: phase = .steady
        case ..<1.6: phase = .counting(3)
        case ..<2.6: phase = .counting(2)
        case ..<3.6: phase = .counting(1)
        default: phase = .ready
        }
    }

    mutating func checkFreshness(now:Double) {
        if let previous, now-previous.delivery>0.5 { loseTracking() }
    }

    private mutating func loseTracking() {
        first=nil
        previous=nil
        phase = .guidance("画面中断，请重新入镜")
    }
}
