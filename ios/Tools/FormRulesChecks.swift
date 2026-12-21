// From ios/
// xcrun swiftc -swift-version 6 MuscleSense/PoseMeter.swift Tools/FormRulesChecks.swift -o /tmp/form-rules && /tmp/form-rules
import Foundation

/// Synthetic detector inputs exercise the event logic. They do not measure real-world accuracy.
@main struct FormRulesChecks {
    private static func p(_ x:Double,_ y:Double,_ c:Double=1) -> PosePoint {
        PosePoint(x:x,y:y,confidence:c)
    }
    private static let stand: PoseSkeleton = [.shoulder:p(400,300), .elbow:p(400,425), .wrist:p(400,550), .hip:p(400,510), .knee:p(400,680), .ankle:p(400,875)]
    private static let bent: PoseSkeleton = [.shoulder:p(400,420), .hip:p(350,620), .knee:p(530,635), .ankle:p(535,810)]
    private static let push: PoseSkeleton = [.shoulder:p(200,280), .elbow:p(200,400), .wrist:p(200,530), .hip:p(450,355), .knee:p(630,409), .ankle:p(830,469)]
    private static let lower: PoseSkeleton = [.shoulder:p(200,400), .elbow:p(342,427), .wrist:p(320,535), .hip:p(450,427), .knee:p(630,451), .ankle:p(830,469)]
    private static let curled: PoseSkeleton = [.shoulder:p(400,300), .elbow:p(400,425), .wrist:p(300,345), .hip:p(400,510)]
    private static let reach: PoseSkeleton = [.shoulder:p(400,300), .elbow:p(275,300), .wrist:p(150,300), .hip:p(400,510)]
    private static let rack: PoseSkeleton = [.shoulder:p(400,300), .elbow:p(275,300), .wrist:p(275,175), .hip:p(400,510)]
    private static let overhead: PoseSkeleton = [.shoulder:p(400,300), .elbow:p(365,175), .wrist:p(330,50), .hip:p(400,510)]
    private static let press: PoseSkeleton = [.shoulder:p(400,300), .elbow:p(460,395), .wrist:p(337,365), .hip:p(400,510)]
    private static let row: PoseSkeleton = [.shoulder:p(400,300), .elbow:p(445,420), .wrist:p(320,410), .hip:p(400,510)]
    private static let dipped: PoseSkeleton = [.shoulder:p(400,420), .elbow:p(530,425), .wrist:p(530,550), .hip:p(400,630)]
    private static let seated: PoseSkeleton = [.shoulder:p(400,300), .hip:p(400,510), .knee:p(580,510), .ankle:p(580,680)]
    private static let legStraight: PoseSkeleton = [.shoulder:p(400,300), .hip:p(400,510), .knee:p(580,510), .ankle:p(750,510)]
    private static let prone: PoseSkeleton = [.shoulder:p(200,410), .hip:p(400,410), .knee:p(580,410), .ankle:p(750,410)]
    private static let proneBent: PoseSkeleton = [.shoulder:p(200,410), .hip:p(400,410), .knee:p(580,410), .ankle:p(580,240)]
    private static let gluteLow: PoseSkeleton = [.shoulder:p(200,620), .hip:p(400,620), .knee:p(520,470), .ankle:p(585,642)]
    private static let gluteHigh: PoseSkeleton = [.shoulder:p(200,620), .hip:p(378,510), .knee:p(535,415), .ankle:p(585,623)]
    private static let kick: PoseSkeleton = [.shoulder:p(300,300), .hip:p(500,320), .elbow:p(425,300), .wrist:p(425,425)]
    private static let kickEnd: PoseSkeleton = [.shoulder:p(300,300), .hip:p(500,320), .elbow:p(425,300), .wrist:p(550,300)]
    private static let lying: PoseSkeleton = [.shoulder:p(300,300), .hip:p(500,300), .elbow:p(300,175), .wrist:p(300,50)]
    private static let lyingBent: PoseSkeleton = [.shoulder:p(300,300), .hip:p(500,300), .elbow:p(300,175), .wrist:p(175,175)]

    private static func flipped(_ points:PoseSkeleton) -> PoseSkeleton {
        points.mapValues { p(1000-$0.x,$0.y,$0.confidence) }
    }

    private static func cycle(_ ids:[String],_ start:PoseSkeleton,_ end:PoseSkeleton,front:Bool=false) {
        for id in ids {
            let exercise = PoseExercise(rawValue:id)!
            precondition(exercise.hasRules && exercise.viewHint == (front ? "正面取景" : "侧面取景"))
            for mirror in [false,true] {
                var meter = PoseMeter(exercise)
                var result = PoseStatus()
                for (time,pose) in [(0.0,start),(0.18,start),(0.41,end),(0.7,end),(0.98,start),(1.24,start)] {
                    let frame = PoseObservation(width:1000,height:1000,
                        left:front || !mirror ? pose : [:],right:front || mirror ? flipped(pose) : [:])
                    result = meter.read(frame,at:time)
                    precondition(result.quality == .tracking,"\(id) \(time) \(result.message)")
                    precondition(result.secondarySkeleton.isEmpty != front)
                    if time < 1.24 { precondition(result.repetitions == 0) }
                }
                precondition(result.repetitions == 1,"No repetition for \(id) at \(String(describing:result.angle))")
            }
        }
    }


    private static func checkSquatProjection() {
        func pair(_ shoulderY:Double,_ hipY:Double,_ feetY:Double=850) -> PoseObservation {
            let one:PoseSkeleton = [.shoulder:p(400,shoulderY),.hip:p(435,hipY),
                                    .knee:p(400,650),.ankle:p(395,feetY)]
            return PoseObservation(width:1000,height:1000,left:one,right:flipped(one))
        }
        let up=pair(200,440), down=pair(432,620)
        func count(_ bottom:PoseObservation,gap:Double=0) -> Int {
            var meter=PoseMeter(.squat)
            for (time,body) in [(0.0,up),(0.2,up),(0.45,bottom),(0.73,bottom),(0.97+gap,up)] {
                precondition(meter.read(body,at:time).angle == nil)
            }
            return meter.read(up,at:1.17+gap).repetitions
        }
        precondition(count(down)==1,"Expected a full front-view squat")
        precondition(count(pair(315,505))==0)
        precondition(count(pair(432,620,720))==0)
        var partial=down
        partial.right[.ankle]=nil
        precondition(count(partial)==0 && count(down,gap:0.6)==0)
        partial=down
        partial.right[.hip]=up.right[.hip]
        precondition(count(partial)==0)
    }

    private static func checkSetupAndCurl() {
        func hint(_ left:PoseSkeleton,_ right:PoseSkeleton = [:], people:Int=1,action:PoseExercise = .squat) -> String? {
            var meter=PoseMeter(action)
            return meter.read(PoseObservation(width:1000,height:1000,people:people,left:left,right:right),at:0).setupHint
        }
        precondition(hint(stand) == nil && hint(stand,people:2) != nil)
        var clipped=stand
        clipped[.ankle]=nil
        precondition(hint(clipped)?.contains("后退") == true)
        clipped[.ankle]=p(400,985)
        precondition(hint(clipped)?.contains("活动空间") == true)
        clipped[.ankle]=p(990,750)
        precondition(hint(clipped)?.contains("中间") == true)
        let tiny=stand.mapValues { p(400+$0.x/4,400+$0.y/4) }
        precondition(hint(tiny)?.contains("靠近") == true)
        precondition(hint(stand,action:PoseExercise(rawValue:"lateral-raise")!) != nil)
        func curls(_ synchronize:Bool) -> PoseStatus {
            var meter=PoseMeter(.curl)
            var last=PoseStatus()
            for (t,lifted) in [(0.0,false),(0.2,false),(0.45,true),(0.67,true),(1.0,false),(1.2,false)] {
                let one=lifted ? curled : stand
                let two=flipped(synchronize ? one : stand)
                last=meter.read(PoseObservation(width:1000,height:1000,left:one,right:two),at:t)
            }
            return last
        }
        let result=curls(true)
        precondition(result.repetitions == 1 && result.angle == nil && curls(false).repetitions == 0)
    }

    static func main() throws {
        checkSetupAndCurl()
        checkSquatProjection()
        cycle(["squat", "box-squat"],stand,bent)
        cycle(["push-up", "incline-push-up", "decline-push-up"],push,lower)
        cycle(["biceps-curl", "hammer-curl", "barbell-curl", "reverse-curl", "cable-curl", "ez-curl"],stand,curled)
        cycle(["db-front-raise", "bar-front-raise"],stand,reach)
        cycle(["lateral-raise"],stand,reach,front:true)
        cycle(["lateral-machine"],stand,reach,front:true)
        cycle(["db-shoulder-press", "shoulder-press"],rack,overhead,front:true)
        cycle(["pull-up", "chin-up", "assisted-pull-up"],overhead,rack,front:true)
        cycle(["lat-pulldown"],overhead,rack,front:true)
        cycle(["cable-pushdown"],curled,stand)
        cycle(["preacher-machine"],stand,curled)
        cycle(["chest-press"],press,reach)
        cycle(["seated-row", "seated-cable-row"],reach,row)
        cycle(["dip", "assisted-dip"],stand,dipped)
        cycle(["leg-extension"],seated,legStraight)
        cycle(["seated-leg-curl"],legStraight,seated)
        cycle(["leg-curl"],prone,proneBent)
        cycle(["glute-bridge", "band-bridge"],gluteLow,gluteHigh)
        cycle(["hip-thrust"],gluteLow,gluteHigh)
        cycle(["triceps-kickback"],kick,kickEnd)
        cycle(["skullcrusher"],lying,lyingBent)
        struct Library:Decodable { let id,name:String }
        let items=try JSONDecoder().decode([Library].self,from:Data(contentsOf:URL(fileURLWithPath:"../content/exercises.json")))
        var counted=0
        for item in items {
            let e=PoseExercise(rawValue:item.id)!
            precondition(e.name==item.name && !e.cue.isEmpty && !e.setup.isEmpty)
            if e.hasRules { counted += 1 }
            else {
                var meter=PoseMeter(e)
                for t in 0...18 {
                    let status=meter.read(PoseObservation(width:1000,height:1000,left:stand),at:Double(t)/5)
                    precondition(status.quality == .framing && status.validFrames==0 && status.phase=="仅取景" && status.repetitions==0 && status.seconds==0 && status.angle==nil)
                }
            }
        }
        precondition(counted==37)
        // A side-on exercise must recover when the user first faces the
        // camera, then turns so the initially hidden side is the visible one.
        var rotation = PoseMeter(.squat)
        precondition(rotation.read(PoseObservation(width:1000,height:1000,left:stand,right:flipped(stand)),at:0).quality == .waiting)
        precondition(rotation.read(PoseObservation(width:1000,height:1000,right:flipped(stand)),at:0.2).quality == .tracking)
        var front=PoseMeter(PoseExercise(rawValue:"lateral-raise")!)
        let half=PoseObservation(width:1000,height:1000,left:stand)
        precondition(front.read(half,at:0).quality == .waiting)
        var asymmetry=half
        asymmetry.right=flipped(reach)
        precondition(front.read(asymmetry,at:0.2).message.contains("不同步"))
        asymmetry.right[.wrist]=p(800,300,0.1)
        precondition(front.read(asymmetry,at:0.4).quality == .waiting)
        var leg=PoseMeter(PoseExercise(rawValue:"leg-extension")!)
        var offPad=seated
        offPad[.hip]=p(400,390)
        precondition(leg.read(PoseObservation(width:1000,height:1000,left:offPad),at:0).quality == .adjust)
        var rowMeter=PoseMeter(PoseExercise(rawValue:"seated-cable-row")!)
        _=rowMeter.read(PoseObservation(width:1000,height:1000,left:reach),at:0)
        var lean=row
        lean[.shoulder]=p(500,300)
        precondition(rowMeter.read(PoseObservation(width:1000,height:1000,left:lean),at:0.2).message.contains("摆动"))
        var bridge=PoseMeter(PoseExercise(rawValue:"glute-bridge")!)
        var over=gluteHigh
        over[.hip]=p(380,432)
        precondition(bridge.read(PoseObservation(width:1000,height:1000,left:over),at:0).message.contains("抬髋"))
        print("Form rules OK · \(items.count) labels, 36 dynamic routes, framing, left/right availability, posture warnings")
    }
}
