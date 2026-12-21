// From ios/ on macOS:
// xcrun swiftc -swift-version 6 MuscleSense/SelfieFraming.swift Tools/SelfieFramingChecks.swift -o /tmp/selfie-check && /tmp/selfie-check
import Foundation

@main
struct SelfieFramingChecks {
    static func main() {
        let regular = SelfieFraming(width:1280,height:720,horizontalDegrees:70)
        let square = SelfieFraming(width:1280,height:1280,horizontalDegrees:70)
        let wide = SelfieFraming(width:1920,height:1080,horizontalDegrees:100)
        let highRes = SelfieFraming(width:1920,height:1080,horizontalDegrees:70)
        let unknown = SelfieFraming(width:1280,height:720,horizontalDegrees:0)
        precondition(square.expands(regular))
        precondition(wide.preferred(over:square))
        precondition(!highRes.expands(regular))
        precondition(regular.preferred(over:highRes))
        precondition(!unknown.expands(regular))
        precondition(!unknown.expands(unknown))
        precondition(!SelfieFraming(width:1280,height:719,horizontalDegrees:80).compatible)
        precondition(!SelfieFraming(width:3840,height:2160,horizontalDegrees:140).expands(regular))
        precondition(!SelfieFraming(width:1280,height:960,horizontalDegrees:Double.nan).expands(regular))
        print("Selfie framing OK · field of view, square capture, supported sizes and fallback")
    }
}
