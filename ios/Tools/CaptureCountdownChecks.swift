// From ios/ on macOS:
// xcrun swiftc -swift-version 6 MuscleSense/CaptureCountdown.swift Tools/CaptureCountdownChecks.swift -o /tmp/countdown-check && /tmp/countdown-check
import Foundation

@main
struct CaptureCountdownChecks {
    static func main() {
        var gate = CaptureCountdown()
        gate.observe(hint:"请后退一点",frame:0,now:1)
        precondition(gate.phase == .guidance("请后退一点"))
        for i in 0...37 {
            let t = Double(i)/10
            gate.observe(hint:nil,frame:t+1,now:t+2)
            switch i {
            case 0,5: precondition(gate.phase == .steady)
            case 7,15: precondition(gate.phase == .counting(3))
            case 17,25: precondition(gate.phase == .counting(2))
            case 27,35: precondition(gate.phase == .counting(1))
            case 37: precondition(gate.phase == .ready)
            default: break
            }
        }
        // A missing pose, a dropped sequence, or a stale delivery all
        // invalidate the preceding 3-2-1. No timeout can start capture.
        gate.observe(hint:"脚踝未入镜",frame:4.8,now:5.8)
        precondition(gate.phase == .guidance("脚踝未入镜"))
        gate.observe(hint:nil,frame:4.9,now:5.9)
        precondition(gate.phase == .steady)
        gate.observe(hint:nil,frame:5.3,now:6.3)
        gate.observe(hint:nil,frame:5.6,now:6.6)
        precondition(gate.phase == .counting(3))
        gate.checkFreshness(now:7.11)
        guard case .guidance=gate.phase else { preconditionFailure("stale preview") }
        gate.observe(hint:nil,frame:6.5,now:7.5)
        gate.observe(hint:nil,frame:6.9,now:7.9)
        gate.observe(hint:nil,frame:7.5,now:8.2)
        precondition(gate.phase == .steady)
        gate.observe(hint:nil,frame:7.7,now:8.9)
        precondition(gate.phase == .steady)
        gate.observe(hint:nil,frame:.nan,now:9)
        guard case .guidance=gate.phase else { preconditionFailure("invalid timestamp") }
        print("Capture countdown OK · stable start, 3/2/1, framing, dropouts and stale delivery")
    }
}
