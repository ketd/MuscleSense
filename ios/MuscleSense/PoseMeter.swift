import Foundation

// The numbers below are *software event gates* in a 2D camera projection,
// not range-of-motion targets, a score, or a clinical assessment.
// Catalog IDs are matched explicitly. An unknown or untested action always
// falls back to framing only. Sources for each ID are in content/exercises.json.
nonisolated struct PoseExercise: RawRepresentable, Identifiable, Hashable, CaseIterable, Sendable {
    let rawValue: String
    var id: String { rawValue }
    let name: String
    fileprivate let rule: FormRule
    private let libraryCue: String
    var hasRules: Bool { rule != .framing }
    var viewHint: String { rule.spec.viewHint }
    var setup: String {
        switch rawValue {
        case "squat": "拍到肩、髋、膝和双脚。侧面可测膝角，正面全身入镜可辅助计次。"
        case "biceps-curl": "露出肩、髋、肘和手腕。正面请双臂同步，侧面可查看肘角。"
        default: rule.spec.setup
        }
    }
    var cue: String { hasRules ? rule.spec.cue : libraryCue }
    var angleName: String { rule.spec.angle }
    var isFloor: Bool { [.plank,.pushUp,.bridge,.hipThrust,.lyingExtension,.proneCurl].contains(rule) }
    var joints: [PoseJoint] { rule.spec.joints }
    static let squat = PoseExercise(rawValue:"squat")!
    static let curl = PoseExercise(rawValue:"biceps-curl")!
    static let pushUp = PoseExercise(rawValue:"push-up")!
    static let plank = PoseExercise(rawValue:"plank")!
    static let allCases = [squat,pushUp,curl,plank]

    init?(rawValue:String) {
        guard !rawValue.isEmpty else { return nil }
        self.rawValue = rawValue
        (name,rule,libraryCue) = Self.catalog[rawValue] ?? ("自由训练",.framing,FormRule.framing.spec.cue)
    }
    private static let catalog: [String:(String,FormRule,String)] = [
        "push-up": ("俯卧撑", .pushUp, ""),
        "bent-over-row": ("杠铃俯身划船", .framing, "保持俯身角度，让手肘带着杠铃向腹部靠近"),
        "squat": ("徒手深蹲", .squat, ""),
        "lateral-raise": ("哑铃侧平举", .sideRaise, ""),
        "biceps-curl": ("哑铃弯举", .curl, ""),
        "plank": ("平板支撑", .plank, ""),
        "leg-extension": ("坐姿腿屈伸", .legExtension, ""),
        "hammer-curl": ("哑铃锤式弯举", .curl, ""),
        "incline-press": ("上斜哑铃卧推", .framing, "头、上背和臀部贴稳，推起时让手腕保持在手肘上方"),
        "barbell-curl": ("站姿杠铃弯举", .curl, ""),
        "lat-pulldown": ("宽握高位下拉", .pullDown, ""),
        "leg-press": ("45° 倒蹬", .framing, "背臀贴垫，膝盖沿脚尖方向弯曲，整脚推起踏板"),
        "leg-curl": ("俯卧腿弯举", .proneCurl, ""),
        "chest-press": ("坐姿器械推胸", .chestPress, ""),
        "cable-fly": ("站姿绳索夹胸", .framing, "肘部微弯，像环抱一样把双手收向胸前"),
        "trap-bar-deadlift": ("六角杠硬拉", .framing, "双脚踩稳，髋和肩一起上升，站直时收紧臀部"),
        "kettlebell-deadlift": ("壶铃硬拉", .framing, "把壶铃放在双脚之间，推地并伸髋站起"),
        "flat-press": ("平板哑铃卧推", .framing, "双脚踩实，让哑铃沿胸部两侧平稳起落"),
        "dumbbell-fly": ("平板哑铃飞鸟", .framing, "固定微弯的手肘，让双手沿宽弧线开合"),
        "glute-bridge": ("仰卧臀桥", .bridge, ""),
        "incline-push-up": ("上斜俯卧撑", .pushUp, ""),
        "calf-raise": ("站姿提踵", .framing, "前脚掌稳定受力，缓慢抬高和放下脚跟"),
        "shoulder-press": ("坐姿器械推肩", .overheadPress, ""),
        "pec-deck": ("蝴蝶机夹胸", .framing, "肘部保持微弯，双臂沿弧线向胸前靠拢"),
        "seated-row": ("胸托器械划船", .seatedRow, ""),
        "lateral-machine": ("器械侧平举", .lateralMachine, ""),
        "preacher-machine": ("坐姿器械弯举", .preacherCurl, ""),
        "assisted-pull-up": ("助力引体向上", .pullUp, ""),
        "reverse-pec-deck": ("蝴蝶机反向飞鸟", .framing, "胸口贴垫，双臂沿弧线向两侧展开"),
        "assisted-dip": ("助力双杠臂屈伸", .dip, ""),
        "ab-crunch": ("坐姿器械卷腹", .framing, "收紧腹部，让胸廓向骨盆靠近"),
        "back-extension": ("罗马椅背伸", .framing, "从髋部折叠，抬起至躯干与腿对齐"),
        "hip-thrust": ("器械臀推", .hipThrust, ""),
        "hip-abduction": ("坐姿髋外展", .framing, "稳住骨盆，用髋外侧向两边推开靠垫"),
        "hip-adduction": ("坐姿髋内收", .framing, "大腿内侧发力，缓慢把双膝带向中间"),
        "seated-leg-curl": ("坐姿腿弯举", .seatedCurl, ""),
        "seated-calf-raise": ("坐姿提踵", .framing, "前脚掌压稳踏板，抬脚跟顶起膝垫"),
        "cable-pushdown": ("直杆绳索下压", .pushDown, ""),
        "cable-curl": ("低位绳索弯举", .curl, ""),
        "seated-cable-row": ("窄握坐姿绳索划船", .seatedRow, ""),
        "dip": ("双杠臂屈伸", .dip, ""),
        "ab-rollout": ("跪姿健腹轮前滚", .framing, "保持腰背稳定，让轮子向前，收紧躯干再拉回"),
        "db-shoulder-press": ("站姿哑铃推肩", .overheadPress, ""),
        "db-front-raise": ("哑铃前平举", .frontRaise, ""),
        "bar-front-raise": ("杠铃前平举", .frontRaise, ""),
        "rear-fly": ("俯身哑铃反向飞鸟", .framing, "俯身不变，让双肘带动上臂向外展开"),
        "triceps-kickback": ("俯身哑铃臂屈伸", .kickback, ""),
        "db-row": ("哑铃俯身划船", .framing, "稳住躯干，把手肘拉向身体后方"),
        "db-shrug": ("哑铃耸肩", .framing, "手臂自然伸展，让肩膀垂直抬起"),
        "smith-shrug": ("史密斯机耸肩", .framing, "沿导轨向上耸肩，保持肘部角度"),
        "reverse-curl": ("杠铃反向弯举", .curl, ""),
        "ez-curl": ("EZ 杠弯举", .curl, ""),
        "romanian-deadlift": ("杠铃罗马尼亚硬拉", .framing, "髋部向后送，杠铃沿腿前侧下降"),
        "decline-push-up": ("下斜俯卧撑", .pushUp, ""),
        "band-bridge": ("弹力带臀桥", .bridge, ""),
        "crunch": ("仰卧卷腹", .framing, "肋骨向骨盆靠近，双肩缓慢卷离垫面"),
        "pull-up": ("正握引体向上", .pullUp, ""),
        "chin-up": ("反握引体向上", .pullUp, ""),
        "skullcrusher": ("仰卧哑铃臂屈伸", .lyingExtension, ""),
        "box-squat": ("箱式深蹲", .squat, ""),
    ]
}

private nonisolated struct FormSpec: Sendable {
    let start, target: Double
    let angle, viewHint: String
    let joints: [PoseJoint]
    let setup, cue, going, returning: String
    init(_ start:Double,_ target:Double,_ angle:String,_ viewHint:String,_ joints:[PoseJoint],_ setup:String,_ cue:String,_ going:String,_ returning:String) {
        self.start = start; self.target = target; self.angle = angle; self.viewHint = viewHint; self.joints = joints
        self.setup = setup; self.cue = cue; self.going = going; self.returning = returning
    }
}

private nonisolated enum FormRule: Sendable {
    case squat, pushUp, curl, plank, frontRaise, sideRaise, lateralMachine, overheadPress, pullUp, pullDown, pushDown, preacherCurl, chestPress, seatedRow, dip, legExtension, seatedCurl, proneCurl, bridge, hipThrust, kickback, lyingExtension, framing
    var needsBothArms:Bool {
        switch self {
        case .sideRaise,.lateralMachine,.overheadPress,.pullUp,.pullDown: true
        default: false
        }
    }
    var spec: FormSpec {
        switch self {
        case .squat: FormSpec(155, 110, "膝角", "侧面取景", [.shoulder, .hip, .knee, .ankle], "肩、髋、膝和脚踝都要入镜。从站稳开始，屈髋屈膝再站起。", "脚掌踩稳，起身时胸髋同步。", "下降", "起身")
        case .pushUp: FormSpec(150, 105, "肘角", "侧面取景", [.shoulder, .elbow, .wrist, .hip, .knee, .ankle], "拍到手掌与双脚支撑点。先撑起身体，胸和髋一起下降再推起。", "双掌推稳，胸和髋一起升起。", "下降", "推起")
        case .curl: FormSpec(145, 70, "肘角", "侧面取景", [.shoulder, .elbow, .wrist, .hip], "让近侧整条手臂和髋部入镜。从放低位开始。双臂同步，按近侧计次。", "保持上臂稳定，控制回落。", "弯举", "回落")
        case .plank: FormSpec(160, 0, "髋角", "侧面取景", [.shoulder, .elbow, .wrist, .hip, .knee, .ankle], "镜头对准垫子侧面，拍到前臂和双脚。前臂支撑，手肘靠近肩膀下方。", "保持躯干稳定，自然呼吸。", "保持", "保持")
        case .frontRaise: FormSpec(40, 72, "上臂夹角", "侧面取景", [.shoulder, .elbow, .wrist, .hip], "肩、髋与整条手臂入镜。从放低位前举再还原，按近侧计次。", "上臂向前抬起，控制回落。", "前举", "回落")
        case .sideRaise: FormSpec(40, 72, "上臂夹角", "正面取景", [.shoulder, .elbow, .wrist, .hip], "让双臂展开后仍在画面内。从双臂放低位，同步向两侧抬起再还原。", "躯干保持稳定，上臂从两侧抬起。", "侧举", "回落")
        case .lateralMachine: FormSpec(40, 72, "上臂夹角", "正面取景", [.shoulder, .elbow, .hip], "让两侧肩、肘和髋部入镜。从两肘放低开始，向外抬起再还原。", "坐稳，用上臂带动滚垫。", "侧举", "回落")
        case .overheadPress: FormSpec(115, 145, "肘角", "正面取景", [.shoulder, .elbow, .wrist, .hip], "双手推到上方时也要入镜。从两手在肩膀附近开始，上推再还原。", "保持躯干稳定，两手同步上推。", "上推", "回落")
        case .pullUp: FormSpec(145, 95, "肘角", "正面取景", [.shoulder, .elbow, .wrist, .hip], "双手、双肘和髋部都要入镜。从双臂伸展位开始，拉起再还原。", "用双肘向下带动身体，减少侧摆。", "上拉", "回落")
        case .pullDown: FormSpec(145, 105, "肘角", "正面取景", [.shoulder, .elbow, .wrist, .hip], "坐稳，双臂伸向上方也要入镜。从伸展位开始，下拉再还原。", "朝上胸方向下拉，控制还原。", "下拉", "还原")
        case .pushDown: FormSpec(110, 145, "肘角", "侧面取景", [.shoulder, .elbow, .wrist, .hip], "近侧手臂与髋部入镜，从屈肘位向下伸肘后再还原。", "上臂靠近身体，以肘部为轴下压。", "下压", "还原")
        case .preacherCurl: FormSpec(140, 75, "肘角", "侧面取景", [.shoulder, .elbow, .wrist, .hip], "近侧肩、肘、手腕与髋部同时入镜，从放低位弯举再还原。", "上臂贴稳斜垫，控制回落。", "弯举", "回落")
        case .chestPress: FormSpec(115, 145, "肘角", "侧面取景", [.shoulder, .elbow, .wrist, .hip], "拍到肩、肘、髋和握把旁的手腕。从胸前向前推，再缓慢还原。", "背部靠稳，向前平稳推出。", "推胸", "还原")
        case .seatedRow: FormSpec(145, 100, "肘角", "侧面取景", [.shoulder, .elbow, .wrist, .hip], "近侧手臂与髋部入镜。从手臂向前伸展开始，向后拉再还原。", "躯干保持稳定，向后拉肘。", "后拉", "还原")
        case .dip: FormSpec(145, 110, "肘角", "侧面取景", [.shoulder, .elbow, .wrist, .hip], "让近侧整条手臂和髋部清晰入镜。从撑起位屈肘后推起。", "控制身体下降，双手稳稳推起。", "下降", "推起")
        case .legExtension: FormSpec(110, 145, "膝角", "侧面取景", [.shoulder, .hip, .knee, .ankle], "坐稳，露出近侧髋、膝、踝和肩部。从屈膝位伸膝再还原。", "大腿贴稳坐垫，控制回落。", "伸膝", "回落")
        case .seatedCurl: FormSpec(140, 110, "膝角", "侧面取景", [.shoulder, .hip, .knee, .ankle], "坐稳，露出近侧髋、膝、踝和肩部。从小腿抬起位屈膝再还原。", "大腿保持稳定，脚跟向下后方收。", "屈膝", "还原")
        case .proneCurl: FormSpec(145, 110, "膝角", "侧面取景", [.shoulder, .hip, .knee, .ankle], "俯卧，拍到近侧肩、髋、膝和踝。从小腿放低开始，屈膝再还原。", "髋部贴稳垫面，控制脚跟移动。", "屈膝", "还原")
        case .bridge: FormSpec(135, 158, "髋角", "侧面取景", [.shoulder, .hip, .knee, .ankle], "仰卧屈膝，肩、髋、膝和踝都要入镜。从落髋位抬起再还原。", "双脚踩稳，抬髋时避免过度挺腰。", "抬髋", "落髋")
        case .hipThrust: FormSpec(135, 158, "髋角", "侧面取景", [.shoulder, .hip, .knee, .ankle], "拍到肩、髋、膝和踝。从髋部放低位开始，抬髋再还原。", "保持双脚稳定，控制髋部起落。", "抬髋", "落髋")
        case .kickback: FormSpec(110, 145, "肘角", "侧面取景", [.shoulder, .elbow, .wrist, .hip], "拍到俯身时近侧的肩、肘、手腕和髋。从屈肘位开始，向后伸肘再收回。", "固定上臂，控制肘部伸屈。", "伸肘", "还原")
        case .lyingExtension: FormSpec(145, 110, "肘角", "侧面取景", [.shoulder, .elbow, .wrist, .hip], "仰卧，拍到肩、肘、手腕和髋。从手臂上伸开始，屈肘后再伸回。", "保持上臂稳定，控制前臂起落。", "屈肘", "伸肘")
        case .framing: FormSpec(0, 0, "", "全身取景", [.shoulder, .elbow, .wrist, .hip, .knee, .ankle], "请保持单人全身入镜，尽量露出四肢关节。本动作仅提供取景和资料提示。", "保持单人入镜。本动作暂无计次和动作判定。", "", "")
        }
    }
}
nonisolated enum PoseJoint: Int, CaseIterable, Sendable {
    case shoulder, elbow, wrist, hip, knee, ankle
    static let lines: [(Self,Self)] = [(.shoulder,.elbow),(.elbow,.wrist),(.shoulder,.hip),(.hip,.knee),(.knee,.ankle)]
}

nonisolated struct PosePoint: Sendable {
    /// Top-left origin, in upright image pixels. Angle calculations must not
    /// distort the axes by normalizing width and height independently.
    let x, y, confidence: Double
    func visible(in frame:PoseObservation) -> Bool {
        confidence.isFinite && confidence>=0.35 && (0...frame.width).contains(x) && (0...frame.height).contains(y)
    }
    func distance(_ other: Self) -> Double { hypot(x-other.x,y-other.y) }
    func angle(_ first: Self, _ last: Self) -> Double {
        let ax = first.x-x, ay = first.y-y, bx = last.x-x, by = last.y-y
        return atan2(abs(ax*by-ay*bx), ax*bx+ay*by) * 180 / .pi
    }
}

typealias PoseSkeleton = [PoseJoint: PosePoint]

nonisolated struct PoseObservation: Sendable {
    let width, height: Double
    var people = 1
    var left: PoseSkeleton = [:]
    var right: PoseSkeleton = [:]
}

nonisolated struct PoseStatus: Sendable {
    enum Quality: Sendable { case waiting, framing, tracking, adjust }
    var setupHint: String? = "请走到镜头前，保持单人入镜。"
    var quality = Quality.waiting
    var skeleton: PoseSkeleton = [:]
    var secondarySkeleton: PoseSkeleton = [:]
    var message = "请保持单人入镜"
    var phase = "准备"
    var angle: Int?
    var repetitions = 0
    var seconds = 0.0
    var validFrames = 0
    var totalFrames = 0
    var topCorrection: String?
    var trackedFraction: Double { Double(validFrames) / Double(max(1,totalFrames)) }
}

nonisolated struct PoseMeter {
    let exercise: PoseExercise
    private enum Phase { case searching, extended, bent }
    private var phase = Phase.searching
    private var initialTilt,initialArm:Double?
    private var top:PoseSupport?
    private var squatBase:SquatProjection?
    private var pairedCurl = false
    private var since: Double?
    private var lastTime: Double?
    private var lastGood: Double?
    private var started: Double?
    private var lastHold: Double?
    private var usingLeft: Bool?
    private var warned: [String:Int] = [:]
    private var status = PoseStatus()

    init(_ exercise: PoseExercise) { self.exercise = exercise }

    private mutating func forgetCycle() {
        usingLeft = nil
        pairedCurl = false
        squatBase = nil
        initialTilt=nil;initialArm=nil;top=nil
        phase = .searching
        since = nil
        lastHold = nil
        lastGood = nil
        started = nil
    }

    private mutating func unavailable(_ text: String, force: Bool = false) -> PoseStatus {
        if force { forgetCycle() }
        since = nil
        lastHold = nil
        status.quality = .waiting
        status.phase = "等待识别"
        status.message = text
        return status
    }

    private mutating func warning(_ text: String) -> PoseStatus {
        since = nil
        lastHold = nil
        status.quality = .adjust
        status.phase = "调整姿势"
        status.message = text
        warned[text,default:0] += 1
        if warned[text,default:0] >= 3 {
            status.topCorrection = warned.max { $0.value < $1.value }?.key
        }
        return status
    }

    private func confidence(_ skeleton: PoseSkeleton, in frame: PoseObservation) -> Double {
        var result = 1.0
        for joint in exercise.joints {
            guard let p = skeleton[joint], p.confidence >= 0.35, p.confidence.isFinite,
                  p.x >= 0, p.x <= frame.width, p.y >= 0, p.y <= frame.height else { return 0 }
            result = min(result,p.confidence)
        }
        let minSize = max(frame.width,frame.height)
        guard let shoulder = skeleton[.shoulder], let hip = skeleton[.hip],
              shoulder.distance(hip) >= minSize*0.075 else { return 0 }
        for (a,b) in PoseJoint.lines where exercise.joints.contains(a) && exercise.joints.contains(b) {
            guard let start = skeleton[a],let end = skeleton[b],start.distance(end) >= minSize*0.03 else { return 0 }
        }
        return result
    }

    mutating func read(_ frame: PoseObservation, at time: Double) -> PoseStatus {
        guard time.isFinite, lastTime.map({time > $0}) ?? true else { return status }
        lastTime = time
        if let lastGood, time-lastGood > 0.5 { forgetCycle() }
        status.totalFrames += 1
        status.setupHint = frame.setupHint(for:exercise)
        status.skeleton = [:]
        status.secondarySkeleton = [:]
        status.angle = nil
        guard frame.people == 1 else {
            if frame.people > 1 { return unavailable("画面中有多人，请只保留一位训练者。",force:true) }
            return unavailable("未找到身体，请检查光线和取景范围。")
        }
        guard frame.width.isFinite, frame.height.isFinite, frame.width > 0, frame.height > 0 else {
            return unavailable("请检查画面尺寸。")
        }
        if exercise == .squat, usingLeft == nil, let projected = pairedSquat(frame,at:time) {
            return projected
        }
        if exercise == .curl, usingLeft == nil, let frontal=frontCurl(frame,at:time) {
            return frontal
        }
        let left = confidence(frame.left,in:frame), right = confidence(frame.right,in:frame)
        // Never splice one person's left upper arm to their right wrist,
        // or combine opposite sides into a single repetition.
        if let usingLeft {
            if (usingLeft ? left : right) == 0 {
                return unavailable("关节点被遮挡，请保持同一侧入镜。")
            }
        } else if max(left,right) <= 0 {
            return unavailable("关键部位不清晰，请调整距离和光线。")
        }
        // Lock only after a usable frame. During initial positioning the
        // person may turn away from the side that happened to appear first.
        let chosenLeft = usingLeft ?? (left >= right)
        let points = chosenLeft ? frame.left : frame.right
        guard let shoulder = points[.shoulder],let hip = points[.hip] else {
            return unavailable("请让肩部和髋部同时入镜。")
        }
        status.skeleton = points.filter { exercise.joints.contains($0.key) }
        let torso = shoulder.distance(hip)
        let rule = exercise.rule
        let spec = rule.spec
        if !exercise.hasRules {
            usingLeft = chosenLeft
            status.quality = .framing
            status.phase = "仅取景"
            status.message = "已检测到可见关节。本动作只检查取景，未评估姿势。"
            lastGood = time
            return status
        }
        let front = rule.needsBothArms
        if front {
            guard min(left,right)>0, let a = frame.left[.shoulder], let b = frame.right[.shoulder],
                  abs(a.x-b.x) > 0.38*torso else { return unavailable("请正对镜头，让两侧肩部、髋部和手臂同时入镜。") }
            let other = chosenLeft ? frame.right : frame.left
            status.secondarySkeleton = other.filter { exercise.joints.contains($0.key) }
        } else if !exercise.isFloor, let a = frame.left[.shoulder],let b = frame.right[.shoulder],
                 a.confidence>0.5,b.confidence>0.5,a.distance(b)>torso*0.72 {
            return unavailable("请转为侧面，让近侧肩、髋清晰可见。")
        }
        let upper = hip.y-shoulder.y
        if !exercise.isFloor && rule != .kickback && upper < torso*0.32 {
            return unavailable("请保持镜头水平，让肩和髋清晰入镜。")
        }

        let angle: Double
        var otherAngle:Double?
        var support:PoseSupport?
        switch rule {
        case .squat:
            guard let knee=points[.knee],let ankle=points[.ankle],ankle.y-hip.y > 0.2*torso else {
                return unavailable("请让站立侧面的髋、膝、踝同时入镜。")
            }
            angle = knee.angle(hip,ankle)
            if upper < 0.5*torso {
                return warning("上身前倾较多。减小幅度，让胸和髋同步起身。")
            }
        case .curl, .pushDown, .preacherCurl, .chestPress, .seatedRow, .dip, .frontRaise, .kickback, .lyingExtension:
            guard let elbow=points[.elbow], let wrist=points[.wrist] else {
                return unavailable("请让近侧手臂完整入镜。")
            }
            let arm=elbow.angle(shoulder,wrist)
            let upperArm=shoulder.angle(hip,elbow)
            angle = rule == .frontRaise ? upperArm : arm
            let tilt=atan2(shoulder.x-hip.x,upper)*180 / .pi
            switch rule {
            case .curl,.pushDown:
                guard upper > torso*0.65 else { return unavailable("请侧身站稳，保持镜头水平。") }
                if upperArm > 35 {
                    return warning("上臂偏离躯干。保持上臂靠近身体，控制肘部屈伸。")
                }
            case .preacherCurl:
                if let initialArm, abs(upperArm-initialArm)>22 {
                    return warning("上臂角度变化较大，检查上臂是否贴稳斜垫。")
                }
            case .seatedRow,.chestPress:
                guard abs(wrist.y-shoulder.y) < torso*(rule == .chestPress ? 0.52 : 1.0) else {
                    return unavailable("请露出手腕和握把，身体侧面朝向镜头。")
                }
                if let initialTilt,abs(tilt-initialTilt)>18 {
                    return warning("躯干角度变化较大，请坐稳，避免前后摆动。")
                }
                if rule == .chestPress && abs(wrist.y-shoulder.y)>torso*0.38 {
                    return warning("握把偏离胸部高度。检查座位高度与手腕位置。")
                }
                if arm>=145 && abs(wrist.x-shoulder.x)<torso*0.50 {
                    return unavailable("请从侧面拍摄整条手臂，避免肩肘重叠。")
                }
            case .dip:
                guard wrist.y>shoulder.y+torso*0.25 else { return unavailable("请让双手与支撑位置入镜。") }
                if let initialTilt,abs(tilt-initialTilt)>24 { return warning("身体摆动较大，尝试稳定躯干再屈肘。") }
            case .frontRaise:
                if upper<torso*0.9 { return warning("上身倾斜较多，保持站稳，避免摆动借力。") }
                if arm<125 { return warning("手肘弯曲较多，请保持轻微屈肘。") }
                if angle>113 { return warning("上臂明显高于肩部，尝试在肩部附近还原。") }
            case .kickback:
                guard abs(shoulder.x-hip.x)>torso*0.53 else { return unavailable("请从侧面拍到俯身后的肩、肘和髋。") }
                if upperArm>35 { return warning("上臂偏离躯干较多。稳住上臂再伸肘。") }
            case .lyingExtension:
                guard abs(shoulder.x-hip.x)>torso*0.8 else { return unavailable("请从侧面拍到仰卧时的肩、髋和手臂。") }
                if shoulder.y-elbow.y < torso*0.18 || abs(elbow.x-shoulder.x)>torso*0.30 {
                    return warning("上臂偏离起始位置，保持上臂稳定再屈肘。")
                }
            default: break
            }
            if initialTilt == nil && spec.atStart(angle) {
                initialTilt=tilt; initialArm=upperArm
            }
        case .sideRaise,.lateralMachine,.overheadPress,.pullUp,.pullDown:
            let opposite = chosenLeft ? frame.right : frame.left
            guard let elbow=points[.elbow],let shoulderB=opposite[.shoulder],
                  let elbowB=opposite[.elbow],let hipB=opposite[.hip] else {
                return unavailable("请露出双肩和双肘。")
            }
            let lean = abs(shoulder.x+shoulderB.x-hip.x-hipB.x)/2
            if lean>torso*0.29 { return warning("上身偏向一侧。先稳住躯干再继续。") }
            if rule == .sideRaise || rule == .lateralMachine {
                angle=shoulder.angle(hip,elbow)
                otherAngle=shoulderB.angle(hipB,elbowB)
                if rule == .sideRaise,let wrist=points[.wrist],let wristB=opposite[.wrist],
                   min(elbow.angle(shoulder,wrist),elbowB.angle(shoulderB,wristB)) < 125 {
                    return warning("手肘弯曲较多，请保持轻微屈肘。")
                }
                if max(angle,otherAngle ?? angle)>113 { return warning("上臂明显高于肩部，尝试在肩部附近还原。") }
            } else {
                guard let wrist=points[.wrist],let wristB=opposite[.wrist],
                      wrist.y<elbow.y, wristB.y<elbowB.y else {
                    return unavailable("请正对镜头，露出双肘与上方的双手。")
                }
                angle=elbow.angle(shoulder,wrist)
                otherAngle=elbowB.angle(shoulderB,wristB)
                if angle>=145 && (shoulder.y-wrist.y < torso*0.5 || shoulderB.y-wristB.y < torso*0.5) {
                    return unavailable("双手上举时需要完整入镜，请留出头顶空间。")
                }
            }
            if let otherAngle,abs(angle-otherAngle)>31 {
                return warning("两侧手臂不同步。请正对镜头，控制两侧速度。")
            }
        case .legExtension,.seatedCurl,.proneCurl,.bridge,.hipThrust:
            guard let knee=points[.knee],let ankle=points[.ankle] else {
                return unavailable("请让肩、髋、膝、踝都入镜。")
            }
            let leg = knee.angle(hip,ankle)
            switch rule {
            case .bridge,.hipThrust:
                guard abs(knee.x-shoulder.x)>torso*0.85 && ankle.y>knee.y+torso*0.20 else {
                    return unavailable("请侧面拍到肩和脚的支撑点。")
                }
                angle=hip.angle(shoulder,knee)
                let axis = shoulder.y+(knee.y-shoulder.y)*(hip.x-shoulder.x)/(knee.x-shoulder.x)
                if hip.y < axis-torso*0.13 { return warning("髋部高出肩膝连线较多，请减小抬髋幅度。") }
                if leg>150 { return warning("请检查屈膝支撑位置，让双脚踩稳。") }
            case .proneCurl:
                guard abs(shoulder.x-hip.x)>torso*0.8 else { return unavailable("请侧面拍到俯卧时的躯干与小腿。") }
                angle = leg
                if abs(hip.y-knee.y)>torso*0.4 { return warning("大腿倾斜较多，请检查髋部是否贴稳垫面。") }
            default:
                guard abs(knee.x-hip.x)>torso*0.36 && upper>torso*0.6 else {
                    return unavailable("请正侧面拍摄坐姿，露出近侧大腿和小腿。")
                }
                angle = leg
                if abs(hip.y-knee.y)>torso*0.33 { return warning("大腿倾斜较多，请检查是否坐稳、腿部是否贴好靠垫。") }
            }
        case .pushUp,.plank:
            guard let elbow=points[.elbow],let wrist=points[.wrist],
                  let knee=points[.knee],let ankle=points[.ankle] else {
                return unavailable("请从侧面拍到全身。")
            }
            let inclined = exercise != .pushUp && rule == .pushUp
            guard abs(ankle.y-shoulder.y) < abs(ankle.x-shoulder.x)*(inclined ? 1.25 : 0.65),
                  abs(ankle.x-shoulder.x)>torso*(inclined ? 1.2 : 1.5) else {
                return unavailable("请从侧面拍摄，肩和脚踝都要入镜。")
            }
            let arm=elbow.angle(shoulder,wrist)
            let alignment=hip.angle(shoulder,ankle)
            angle = rule == .plank ? alignment : arm
            status.angle = Int(angle.rounded())
            if alignment<160 {
                let line = shoulder.y+(ankle.y-shoulder.y)*(hip.x-shoulder.x)/(ankle.x-shoulder.x)
                let fault = hip.y > line ? "髋部偏低" : "髋部偏高"
                return warning(fault+"。先休息，再让肩、髋和脚踝对齐。")
            }
            if knee.angle(hip,ankle)<145 { return warning("腿部弯曲。重新调整支撑位置，让身体保持一条直线。") }
            if rule == .plank {
                guard elbow.y-shoulder.y > torso*0.28, (50...135).contains(arm),
                      abs(elbow.x-shoulder.x) <= torso*0.5 else {
                    return warning("请以前臂支撑，让肘部位于肩膀下方。")
                }
            } else {
                if wrist.y<=shoulder.y { return unavailable("请用手掌撑稳，让手腕和肘部保持可见。") }
                support=PoseSupport(shoulder,hip,wrist,ankle)
            }
        case .framing: return status
        }

        usingLeft = chosenLeft
        status.angle = Int(((angle + (otherAngle ?? angle))/2).rounded())
        status.quality = .tracking
        status.validFrames += 1
        status.message = exercise.cue
        lastGood = time
        if exercise == .plank {
            if let previous = lastHold { status.seconds += time-previous }
            lastHold = time
            status.phase = "保持支撑"
        } else {
            updateRepetition(angle:angle,other:otherAngle,support:support,time:time)
        }
        return status
    }

    private mutating func stable(_ condition: Bool, time: Double) -> Bool {
        guard condition else { since = nil; return false }
        guard let since else { self.since = time; return false }
        // The floor lockout and full return still apply. A brief peak can
        // span just two samples at 15 fps for bridges and two-arm curls.
        let dwell = pairedCurl || exercise.rule == .bridge ? 0.065 : 0.14
        if time-since < dwell { return false }
        self.since = nil
        return true
    }

    private mutating func updateRepetition(angle:Double,other:Double?,support:PoseSupport?,time:Double) {
        let spec=exercise.rule.spec
        let returned = support.map { $0.height >= (top?.height ?? $0.height)*0.85 } ?? true
        let start=spec.atStart(angle) && spec.atStart(other ?? angle) && returned
        let target=(spec.atTarget(angle) && spec.atTarget(other ?? angle)) ||
            (angle<=135 && (support?.lowered(from:top) ?? false))
        advance(start:start,target:target,support:support,time:time)
    }

    // A curl towards the camera foreshortens the forearm. When both
    // sides face the lens, use wrist travel relative to each elbow instead.
    private mutating func frontCurl(_ frame:PoseObservation,at time:Double) -> PoseStatus? {
        let left=frame.left, right=frame.right
        guard let a=left[.shoulder],let b=right[.shoulder],let h=left[.hip],let i=right[.hip],
              let e=left[.elbow],let f=right[.elbow],let w=left[.wrist],let v=right[.wrist],
              [a,b,h,i,e,f,w,v].allSatisfy({ $0.visible(in:frame) }),
              frontFacing(a,b,h,i) else {
            return pairedCurl ? unavailable("请正对镜头，让两侧手臂同时入镜。") : nil
        }
        let length=(a.distance(h)+b.distance(i))/2
        guard length > min(frame.width,frame.height)*0.12,
              min(h.y-a.y,i.y-b.y)>length*0.7 else { return unavailable("请站稳，露出双肩和髋部。") }
        guard min(e.y-a.y,f.y-b.y)>length*0.26,
              max(abs(a.x-e.x),abs(b.x-f.x))<length*0.4 else {
            return unavailable("请让两侧肘部保持在肩下。")
        }
        pairedCurl=true
        let down=min(w.y-e.y,v.y-f.y)>0.24*length
        let up=max(w.y-e.y,v.y-f.y) < -0.12*length
        lastGood=time
        status.quality = .tracking
        status.validFrames += 1
        status.skeleton=left.filter { exercise.joints.contains($0.key) }
        status.secondarySkeleton=right.filter { exercise.joints.contains($0.key) }
        status.message="双臂同步计次。侧面拍摄可查看肘角。"
        advance(start:down,target:up,support:nil,time:time)
        return status
    }

    // A front or oblique knee angle is foreshortened. Count only when both
    // hips and shoulders travel together over fixed feet, without grading form.
    private mutating func pairedSquat(_ frame:PoseObservation,at time:Double) -> PoseStatus? {
        guard let now = SquatProjection(frame) else {
            if phase == .searching { squatBase=nil; since=nil; return nil }
            return unavailable("请让两侧肩、髋、膝和脚踝都入镜。")
        }
        if squatBase == nil {
            guard now.standing else { return nil }
            squatBase = now
            since = nil
        }
        guard let base=squatBase, now.isAligned(with:base) else {
            return unavailable("请固定镜头，重新站稳。",force:true)
        }
        lastGood = time
        let start = now.standing && now.height >= 0.88*base.height
        let target = now.leftHeight < base.leftHeight*0.76 &&
            now.rightHeight < base.rightHeight*0.76 &&
            now.shoulderHeight < base.shoulderHeight - base.height*0.18
        if phase == .searching && !start { return unavailable("请先站稳。",force:true) }
        status.message = "双侧计次中。侧面拍摄可查看膝角。"
        advance(start:start,target:target,support:nil,time:time)
        if phase == .searching {
            status.quality = .waiting
            status.message = "请站稳并保持全身入镜。"
            return status
        }
        status.skeleton = frame.left.filter { exercise.joints.contains($0.key) }
        status.secondarySkeleton = frame.right.filter { exercise.joints.contains($0.key) }
        status.validFrames += 1
        status.quality = .tracking
        return status
    }

    private mutating func advance(start:Bool,target:Bool,support:PoseSupport?,time:Double) {
        let spec=exercise.rule.spec
        switch phase {
        case .searching:
            status.phase = "回到起点"
            status.message = pairedCurl ? "请先自然放低双手。" : exercise.setup
            if stable(start,time:time) {
                phase = .extended
                started = time
                top=support
                status.phase = "已就位"
            }
        case .extended:
            status.phase = start ? "已就位" : spec.going
            if start { started = time }
            if stable(target,time:time) {
                phase = .bent
                status.phase = "转换方向"
            }
        case .bent:
            status.phase = spec.returning
            if stable(start,time:time) {
                if let started, time-started >= 0.7 {
                    status.repetitions += 1
                    status.phase = "完成一次"
                } else {
                    status.phase = "未计入"
                    status.message = "变化太快，尝试平稳控制动作。"
                }
                phase = .extended
                started = time
                top=support
            }
        }
    }
}

private extension FormSpec {
    nonisolated func atStart(_ angle:Double) -> Bool { start > target ? angle >= start : angle <= start }
    nonisolated func atTarget(_ angle:Double) -> Bool { start > target ? angle <= target : angle >= target }
}

/// Side-on elbow occlusion may flatten the projected elbow angle. In that case
/// require visible lowering at both joints relative to stationary hand/foot supports.
private nonisolated struct PoseSupport {
    let torso, height, lift, span, slope:Double
    init(_ shoulder:PosePoint,_ hip:PosePoint,_ wrist:PosePoint,_ ankle:PosePoint) {
        torso=shoulder.distance(hip)
        height=(wrist.y-shoulder.y)/torso
        lift=(ankle.y-hip.y)/torso
        span=abs(ankle.x-wrist.x)/torso
        slope=(ankle.y-wrist.y)/torso
    }
    func lowered(from top:Self?) -> Bool {
        guard let top else { return false }
        return top.height>=0.65 && (0.8...1.25).contains(torso/top.torso) &&
               abs(top.span-span)<0.42 && abs(top.slope-slope)<0.25 &&
               height < top.height*0.75 && top.lift-lift>0.12
    }
}

/// Image-space measurements relative to the standing frame. A projected
/// thigh can be very short at the bottom, so do not derive an angle there.
private nonisolated struct SquatProjection {
    let leftHeight,rightHeight,shoulderHeight:Double
    let leftFoot,rightFoot:PosePoint
    let standing:Bool
    var height:Double { (leftHeight+rightHeight)/2 }

    init?(_ f:PoseObservation) {
        func joint(_ side:PoseSkeleton,_ name:PoseJoint) -> PosePoint? {
            guard let p=side[name],p.visible(in:f) else {return nil}
            return p
        }
        guard let s=joint(f.left,.shoulder),let h=joint(f.left,.hip),let k=joint(f.left,.knee),let a=joint(f.left,.ankle),
              let t=joint(f.right,.shoulder),let i=joint(f.right,.hip),let l=joint(f.right,.knee),let b=joint(f.right,.ankle) else {return nil}
        let torso=(s.distance(h)+t.distance(i))/2
        guard torso > min(f.width,f.height)*0.055,
              min(h.y-s.y,i.y-t.y)>torso*0.32, min(a.y-k.y,b.y-l.y)>torso*0.18,
              abs(a.x-b.x)>torso*0.18, abs(h.x-i.x)>torso*0.14 else {return nil}
        leftFoot=a;rightFoot=b
        leftHeight=a.y-h.y;rightHeight=b.y-i.y
        shoulderHeight=(a.y-s.y+b.y-t.y)/2
        standing = torso > min(f.width,f.height)*0.09 && min(leftHeight,rightHeight)>torso*1.05 &&
                   min(k.y-h.y,l.y-i.y)>torso*0.38 &&
                   min(k.angle(h,a),l.angle(i,b))>140
    }

    func isAligned(with base:Self) -> Bool {
        // A detector may swap L/R at the bottom. Compare the two foot
        // locations as a pair without switching the single-side rule.
        let direct=max(leftFoot.distance(base.leftFoot),rightFoot.distance(base.rightFoot))
        let swapped=max(leftFoot.distance(base.rightFoot),rightFoot.distance(base.leftFoot))
        return min(direct,swapped) < base.height*0.20
    }
}

private nonisolated func frontFacing(_ a:PosePoint,_ b:PosePoint,_ h:PosePoint,_ i:PosePoint) -> Bool {
    let length=(a.distance(h)+b.distance(i))/2
    return abs(a.x-b.x)>length*0.50 && abs(h.x-i.x)>length*0.25
}

private extension PoseObservation {
    /// Give positioning advice for the joints this exercise needs. A side
    /// view requires one intact chain, never a mixture of left and right.
    nonisolated func setupHint(for exercise:PoseExercise) -> String? {
        if people > 1 { return "画面中有多人，请只保留一位训练者。" }
        guard people == 1, width.isFinite, height.isFinite, width > 0, height > 0 else {
            return "请走到镜头前，保持单人入镜。"
        }
        let required = exercise.joints
        let sides = [left,right].map { side in
            side.filter { key,p in
                required.contains(key) && p.visible(in:self)
            }
        }
        guard let best=sides.max(by:{ $0.count < $1.count }), !best.isEmpty else {
            return "请走到镜头前，保持单人入镜。"
        }
        var paired=exercise.rule.needsBothArms
        if (exercise == .curl || exercise == .squat),
           let a=left[.shoulder],let b=right[.shoulder],let h=left[.hip],let i=right[.hip],
           [a,b,h,i].allSatisfy({$0.visible(in:self)}),frontFacing(a,b,h,i) { paired=true }
        let chosen = paired ? sides : [best]
        let points = chosen.flatMap { $0.values }
        let farther = exercise.isFloor ? "请把手机放远一些" : "请后退一点"
        if points.contains(where:{ $0.x < width*0.04 || $0.x > width*0.96 }) {
            return "身体靠近画面边缘，往画面中间移一点。"
        }
        if points.contains(where:{ $0.y < height*0.045 || $0.y > height*0.955 }) {
            return farther+"，上下留出活动空间。"
        }
        if required.contains(.ankle) && chosen.contains(where:{$0[.ankle]==nil}) {
            return farther+"，让脚踝也进入画面。"
        }
        if best[.shoulder] == nil || best[.hip] == nil {
            return farther+"，让肩膀和髋部同时入镜。"
        }
        if chosen.contains(where:{ $0.count < required.count }) {
            if required.contains(.wrist) && chosen.contains(where:{ $0[.wrist] == nil }) {
                return "请让手腕入镜，别让器械挡住手臂。"
            }
            return exercise.rule.needsBothArms ? "请正对镜头，露出两侧手臂。" : "请调整机位，露出同一侧的关节。"
        }
        guard let shoulder=best[.shoulder],let hip=best[.hip] else { return farther }
        let torso=shoulder.distance(hip)
        if torso < max(width,height)*0.085 { return "离镜头有点远，请靠近一些。" }
        if torso > min(width,height)*0.68 { return farther+"，给动作留出空间。" }
        if exercise.rule.needsBothArms, let a=left[.shoulder],let b=right[.shoulder],
           abs(a.x-b.x) < torso*0.38 { return "请正对镜头，露出两侧手臂。" }
        return nil
    }
}
