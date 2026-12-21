// From ios/
// xcrun swiftc -swift-version 6 MuscleSense/{PoseMeter,PoseRecognition}.swift Tools/PoseChecks.swift -o /tmp/pose-check && /tmp/pose-check
// Optional: supply a local video path and action id to exercise the real decoder and Vision.
import Foundation
import CoreGraphics

@main
struct PoseChecks {
    private static func p(_ x:Double,_ y:Double,_ confidence:Double = 1) -> PosePoint {
        PosePoint(x:x,y:y,confidence:confidence)
    }
    private static let tall: PoseSkeleton = [
        .shoulder:p(250,100),.hip:p(250,280),.knee:p(250,460),.ankle:p(250,640),
        .elbow:p(250,206),.wrist:p(250,327)
    ]
    private static let low: PoseSkeleton = [
        .shoulder:p(190,282),.hip:p(126,460),.knee:p(302,464),.ankle:p(250,640)
    ]
    private static let curled: PoseSkeleton = [
        .shoulder:p(250,100),.hip:p(250,280),.elbow:p(252,206),.wrist:p(334,120)
    ]
    private static let push: PoseSkeleton = [
        .shoulder:p(125,215),.elbow:p(125,315),.wrist:p(125,415),
        .hip:p(325,260),.knee:p(485,296),.ankle:p(645,332)
    ]
    private static let down: PoseSkeleton = [
        .shoulder:p(125,329),.elbow:p(208,384),.wrist:p(125,415),
        .hip:p(325,330),.knee:p(485,331),.ankle:p(645,332)
    ]
    private static let plank: PoseSkeleton = [
        .shoulder:p(172,297),.elbow:p(170,410),.wrist:p(55,411),
        .hip:p(372,320),.knee:p(522,340),.ankle:p(672,360)
    ]

    private static func frame(_ side:PoseSkeleton,flip:Bool=false) -> PoseObservation {
        if flip {
            let mirrored = side.mapValues { p(900-$0.x,$0.y,$0.confidence) }
            return PoseObservation(width:900,height:720,right:mirrored)
        }
        return PoseObservation(width:900,height:720,left:side)
    }

    private static func roundTrip(_ kind:PoseExercise,_ start:PoseSkeleton,_ end:PoseSkeleton,flip:Bool) {
        var meter = PoseMeter(kind)
        var status = PoseStatus()
        let a = frame(start,flip:flip), b = frame(end,flip:flip)
        for offset in [0.0,1.2] {
            for (t,f) in [(0.0,a),(0.18,a),(0.48,b),(0.69,b),(0.90,a),(1.08,a)] {
                status = meter.read(f,at:offset+t)
                precondition(status.quality == .tracking,"\(kind) \(status.message)")
            }
        }
        precondition(status.repetitions == 2 && status.validFrames == 12)
        precondition(meter.read(a,at:1.08).totalFrames == 12)
    }

    private static func checks() {
        for mirror in [false,true] {
            roundTrip(.squat,tall,low,flip:mirror)
            roundTrip(.pushUp,push,down,flip:mirror)
            roundTrip(.curl,tall,curled,flip:mirror)
        }
        var wrong = PoseMeter(.pushUp)
        precondition(wrong.read(frame(tall),at:0).quality == .waiting)
        precondition(wrong.read(frame(curled),at:1).quality == .waiting)
        var sag = push
        sag[.hip] = p(325,342)
        precondition(wrong.read(frame(sag),at:2).message.contains("偏低"))
        sag[.hip] = p(325,183)
        precondition(wrong.read(frame(sag),at:3).message.contains("偏高"))
        var curling = PoseMeter(.curl)
        var elbow = curled
        elbow[.elbow] = p(350,164)
        precondition(curling.read(frame(elbow),at:0).quality == .adjust)
        var tilted = low
        tilted[.shoulder] = p(288,396)
        var squat = PoseMeter(.squat)
        precondition(squat.read(frame(tilted),at:0).quality == .adjust)
        var frontal = frame(tall)
        frontal.right[.shoulder] = p(410,100)
        precondition(squat.read(frontal,at:0.3).quality == .waiting)

        let a = frame(tall),b = frame(low)
        var loss = PoseMeter(.squat)
        var obscured = a
        obscured.left[.knee] = p(250,460,0.1)
        var crowd = a
        crowd.people = 2
        for (t,point) in [(0.0,a),(0.17,a),(0.44,b),(0.61,b),(0.74,crowd),(0.90,a),(1.15,a),
                          (1.5,b),(1.72,b),(2.1,obscured),(2.31,a),(2.56,a)] {
            let status = loss.read(point,at:t)
            precondition(status.repetitions == 0)
            if t == 0.74 || t == 2.1 { precondition(status.skeleton.isEmpty && status.quality == .waiting) }
        }
        var alternating = PoseMeter(.squat)
        for (t,point) in [(0.0,a),(0.17,a),(0.44,b),(0.61,b),(0.90,frame(tall,flip:true)),(1.08,frame(tall,flip:true))] {
            precondition(alternating.read(point,at:t).repetitions == 0)
        }
        var fast = PoseMeter(.squat)
        for (t,point) in [(0.0,a),(0.17,a),(0.24,b),(0.41,b),(0.50,a),(0.66,a)] {
            precondition(fast.read(point,at:t).repetitions == 0)
        }
        var hold = PoseMeter(.plank)
        let pose = frame(plank)
        var final = PoseStatus()
        for (t,f) in [(0.0,pose),(0.2,pose),(0.5,pose),(0.7,frame(sag)),(0.8,pose),
                      (1.1,pose),(2.2,pose),(2.4,pose),(2.6,crowd),(3.1,pose)] {
            final = hold.read(f,at:t)
        }
        precondition(abs(final.seconds - 1.0)<0.0001 && final.repetitions == 0)
        precondition(PoseRecognition.cameraOrientation(90) == .right)
        precondition(PoseRecognition.cameraOrientation(-90) == .left)
        precondition(PoseRecognition.movieOrientation(.init(rotationAngle:.pi)) == .down)
        precondition(PoseRecognition.movieOrientation(.init(scaleX:-1,y:1)) == .upMirrored)
        precondition(PoseRecognition.movieOrientation(.init(rotationAngle:.pi/2)) == .right)
        print("Pose checks passed · mirrored reps, hold timing, framing, form cues, confidence, orientation, loss and multiple people")
    }

    static func main() async throws {
        checks()
        if CommandLine.arguments.count == 3, let action = PoseExercise(rawValue:CommandLine.arguments[2]) {
            let file = URL(filePath:CommandLine.arguments[1])
            let result = try await PoseRecognition.readMovie(file,exercise:action) { _ in }
            print("Vision · \(result.validFrames)/\(result.totalFrames) frames, \(result.repetitions) reps, \(result.seconds) s")
        }
    }
}
