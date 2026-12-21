package com.musclesense.app

import kotlin.math.abs
import kotlin.math.acos
import kotlin.math.hypot
import kotlin.math.roundToInt

/** ML Kit landmark IDs. A side is selected as a unit, never one joint at a time. */
internal const val SHOULDER = 11
internal const val ELBOW = 13
internal const val WRIST = 15
internal const val HIP = 23
internal const val KNEE = 25
internal const val ANKLE = 27

internal data class PosePoint(val x: Float, val y: Float, val confidence: Float = 1f) {
    fun distance(p: PosePoint) = hypot(x - p.x, y - p.y)
    fun visible(width: Int, height: Int) = x.isFinite() && y.isFinite() &&
        x in 0f..width.toFloat() && y in 0f..height.toFloat() && confidence.isFinite() && confidence >= .60f
}

// Catalog IDs are matched explicitly. An unknown or untested action always
// falls back to framing only. Sources for each ID are in content/exercises.json.
internal enum class FormRule(
    val start:Int, val target:Int, val angle:String, val viewHint:String,
    val joints:List<Int>, val setup:String, val cue:String, val going:String, val returning:String,
) {
    Squat(155, 110, "膝角", "侧面取景", listOf(SHOULDER, HIP, KNEE, ANKLE), "肩、髋、膝和脚踝都要入镜。从站稳开始，屈髋屈膝再站起。", "脚掌踩稳，起身时胸髋同步。", "下降", "起身"),
    PushUp(150, 105, "肘角", "侧面取景", listOf(SHOULDER, ELBOW, WRIST, HIP, KNEE, ANKLE), "拍到手掌与双脚支撑点。先撑起身体，胸和髋一起下降再推起。", "双掌推稳，胸和髋一起升起。", "下降", "推起"),
    Curl(145, 70, "肘角", "侧面取景", listOf(SHOULDER, ELBOW, WRIST, HIP), "让近侧整条手臂和髋部入镜。从放低位开始。双臂同步，按近侧计次。", "保持上臂稳定，控制回落。", "弯举", "回落"),
    Plank(160, 0, "髋角", "侧面取景", listOf(SHOULDER, ELBOW, WRIST, HIP, KNEE, ANKLE), "镜头对准垫子侧面，拍到前臂和双脚。前臂支撑，手肘靠近肩膀下方。", "保持躯干稳定，自然呼吸。", "保持", "保持"),
    FrontRaise(40, 72, "上臂夹角", "侧面取景", listOf(SHOULDER, ELBOW, WRIST, HIP), "肩、髋与整条手臂入镜。从放低位前举再还原，按近侧计次。", "上臂向前抬起，控制回落。", "前举", "回落"),
    SideRaise(40, 72, "上臂夹角", "正面取景", listOf(SHOULDER, ELBOW, WRIST, HIP), "让双臂展开后仍在画面内。从双臂放低位，同步向两侧抬起再还原。", "躯干保持稳定，上臂从两侧抬起。", "侧举", "回落"),
    LateralMachine(40, 72, "上臂夹角", "正面取景", listOf(SHOULDER, ELBOW, HIP), "让两侧肩、肘和髋部入镜。从两肘放低开始，向外抬起再还原。", "坐稳，用上臂带动滚垫。", "侧举", "回落"),
    OverheadPress(115, 145, "肘角", "正面取景", listOf(SHOULDER, ELBOW, WRIST, HIP), "双手推到上方时也要入镜。从两手在肩膀附近开始，上推再还原。", "保持躯干稳定，两手同步上推。", "上推", "回落"),
    PullUp(145, 95, "肘角", "正面取景", listOf(SHOULDER, ELBOW, WRIST, HIP), "双手、双肘和髋部都要入镜。从双臂伸展位开始，拉起再还原。", "用双肘向下带动身体，减少侧摆。", "上拉", "回落"),
    PullDown(145, 105, "肘角", "正面取景", listOf(SHOULDER, ELBOW, WRIST, HIP), "坐稳，双臂伸向上方也要入镜。从伸展位开始，下拉再还原。", "朝上胸方向下拉，控制还原。", "下拉", "还原"),
    PushDown(110, 145, "肘角", "侧面取景", listOf(SHOULDER, ELBOW, WRIST, HIP), "近侧手臂与髋部入镜，从屈肘位向下伸肘后再还原。", "上臂靠近身体，以肘部为轴下压。", "下压", "还原"),
    PreacherCurl(140, 75, "肘角", "侧面取景", listOf(SHOULDER, ELBOW, WRIST, HIP), "近侧肩、肘、手腕与髋部同时入镜，从放低位弯举再还原。", "上臂贴稳斜垫，控制回落。", "弯举", "回落"),
    ChestPress(115, 145, "肘角", "侧面取景", listOf(SHOULDER, ELBOW, WRIST, HIP), "拍到肩、肘、髋和握把旁的手腕。从胸前向前推，再缓慢还原。", "背部靠稳，向前平稳推出。", "推胸", "还原"),
    SeatedRow(145, 100, "肘角", "侧面取景", listOf(SHOULDER, ELBOW, WRIST, HIP), "近侧手臂与髋部入镜。从手臂向前伸展开始，向后拉再还原。", "躯干保持稳定，向后拉肘。", "后拉", "还原"),
    Dip(145, 110, "肘角", "侧面取景", listOf(SHOULDER, ELBOW, WRIST, HIP), "让近侧整条手臂和髋部清晰入镜。从撑起位屈肘后推起。", "控制身体下降，双手稳稳推起。", "下降", "推起"),
    LegExtension(110, 145, "膝角", "侧面取景", listOf(SHOULDER, HIP, KNEE, ANKLE), "坐稳，露出近侧髋、膝、踝和肩部。从屈膝位伸膝再还原。", "大腿贴稳坐垫，控制回落。", "伸膝", "回落"),
    SeatedCurl(140, 110, "膝角", "侧面取景", listOf(SHOULDER, HIP, KNEE, ANKLE), "坐稳，露出近侧髋、膝、踝和肩部。从小腿抬起位屈膝再还原。", "大腿保持稳定，脚跟向下后方收。", "屈膝", "还原"),
    ProneCurl(145, 110, "膝角", "侧面取景", listOf(SHOULDER, HIP, KNEE, ANKLE), "俯卧，拍到近侧肩、髋、膝和踝。从小腿放低开始，屈膝再还原。", "髋部贴稳垫面，控制脚跟移动。", "屈膝", "还原"),
    Bridge(135, 158, "髋角", "侧面取景", listOf(SHOULDER, HIP, KNEE, ANKLE), "仰卧屈膝，肩、髋、膝和踝都要入镜。从落髋位抬起再还原。", "双脚踩稳，抬髋时避免过度挺腰。", "抬髋", "落髋"),
    HipThrust(135, 158, "髋角", "侧面取景", listOf(SHOULDER, HIP, KNEE, ANKLE), "拍到肩、髋、膝和踝。从髋部放低位开始，抬髋再还原。", "保持双脚稳定，控制髋部起落。", "抬髋", "落髋"),
    Kickback(110, 145, "肘角", "侧面取景", listOf(SHOULDER, ELBOW, WRIST, HIP), "拍到俯身时近侧的肩、肘、手腕和髋。从屈肘位开始，向后伸肘再收回。", "固定上臂，控制肘部伸屈。", "伸肘", "还原"),
    LyingExtension(145, 110, "肘角", "侧面取景", listOf(SHOULDER, ELBOW, WRIST, HIP), "仰卧，拍到肩、肘、手腕和髋。从手臂上伸开始，屈肘后再伸回。", "保持上臂稳定，控制前臂起落。", "屈肘", "伸肘"),
    Framing(0, 0, "", "全身取景", listOf(SHOULDER, ELBOW, WRIST, HIP, KNEE, ANKLE), "请保持单人全身入镜，尽量露出四肢关节。本动作仅提供取景和资料提示。", "保持单人入镜。本动作暂无计次和动作判定。", "", ""),
}

@ConsistentCopyVisibility
internal data class PoseAction private constructor(
    val id:String, val title:String, val rule:FormRule, private val libraryCue:String="",
) : java.io.Serializable {
    val needsBothArms get() = when (rule) {
        FormRule.SideRaise,FormRule.LateralMachine,FormRule.OverheadPress,FormRule.PullUp,FormRule.PullDown -> true
        else -> false
    }
    val hasRules get() = rule != FormRule.Framing
    val viewHint get() = rule.viewHint
    val instruction get() = when(id) {
        "squat" -> "拍到肩、髋、膝和双脚。侧面可测膝角，正面全身入镜可辅助计次。"
        "biceps-curl" -> "露出肩、髋、肘和手腕。正面请双臂同步，侧面可查看肘角。"
        else -> rule.setup
    }
    val angleName get() = rule.angle
    val landmarks get() = rule.joints
    val cue get() = if(hasRules) rule.cue else libraryCue
    val firstHint get() = instruction

    companion object {
        fun forId(id:String):PoseAction = when(id) {
            "push-up" -> PoseAction(id, "俯卧撑", FormRule.PushUp)
            "bent-over-row" -> PoseAction(id, "杠铃俯身划船", FormRule.Framing, "保持俯身角度，让手肘带着杠铃向腹部靠近")
            "squat" -> PoseAction(id, "徒手深蹲", FormRule.Squat)
            "lateral-raise" -> PoseAction(id, "哑铃侧平举", FormRule.SideRaise)
            "biceps-curl" -> PoseAction(id, "哑铃弯举", FormRule.Curl)
            "plank" -> PoseAction(id, "平板支撑", FormRule.Plank)
            "leg-extension" -> PoseAction(id, "坐姿腿屈伸", FormRule.LegExtension)
            "hammer-curl" -> PoseAction(id, "哑铃锤式弯举", FormRule.Curl)
            "incline-press" -> PoseAction(id, "上斜哑铃卧推", FormRule.Framing, "头、上背和臀部贴稳，推起时让手腕保持在手肘上方")
            "barbell-curl" -> PoseAction(id, "站姿杠铃弯举", FormRule.Curl)
            "lat-pulldown" -> PoseAction(id, "宽握高位下拉", FormRule.PullDown)
            "leg-press" -> PoseAction(id, "45° 倒蹬", FormRule.Framing, "背臀贴垫，膝盖沿脚尖方向弯曲，整脚推起踏板")
            "leg-curl" -> PoseAction(id, "俯卧腿弯举", FormRule.ProneCurl)
            "chest-press" -> PoseAction(id, "坐姿器械推胸", FormRule.ChestPress)
            "cable-fly" -> PoseAction(id, "站姿绳索夹胸", FormRule.Framing, "肘部微弯，像环抱一样把双手收向胸前")
            "trap-bar-deadlift" -> PoseAction(id, "六角杠硬拉", FormRule.Framing, "双脚踩稳，髋和肩一起上升，站直时收紧臀部")
            "kettlebell-deadlift" -> PoseAction(id, "壶铃硬拉", FormRule.Framing, "把壶铃放在双脚之间，推地并伸髋站起")
            "flat-press" -> PoseAction(id, "平板哑铃卧推", FormRule.Framing, "双脚踩实，让哑铃沿胸部两侧平稳起落")
            "dumbbell-fly" -> PoseAction(id, "平板哑铃飞鸟", FormRule.Framing, "固定微弯的手肘，让双手沿宽弧线开合")
            "glute-bridge" -> PoseAction(id, "仰卧臀桥", FormRule.Bridge)
            "incline-push-up" -> PoseAction(id, "上斜俯卧撑", FormRule.PushUp)
            "calf-raise" -> PoseAction(id, "站姿提踵", FormRule.Framing, "前脚掌稳定受力，缓慢抬高和放下脚跟")
            "shoulder-press" -> PoseAction(id, "坐姿器械推肩", FormRule.OverheadPress)
            "pec-deck" -> PoseAction(id, "蝴蝶机夹胸", FormRule.Framing, "肘部保持微弯，双臂沿弧线向胸前靠拢")
            "seated-row" -> PoseAction(id, "胸托器械划船", FormRule.SeatedRow)
            "lateral-machine" -> PoseAction(id, "器械侧平举", FormRule.LateralMachine)
            "preacher-machine" -> PoseAction(id, "坐姿器械弯举", FormRule.PreacherCurl)
            "assisted-pull-up" -> PoseAction(id, "助力引体向上", FormRule.PullUp)
            "reverse-pec-deck" -> PoseAction(id, "蝴蝶机反向飞鸟", FormRule.Framing, "胸口贴垫，双臂沿弧线向两侧展开")
            "assisted-dip" -> PoseAction(id, "助力双杠臂屈伸", FormRule.Dip)
            "ab-crunch" -> PoseAction(id, "坐姿器械卷腹", FormRule.Framing, "收紧腹部，让胸廓向骨盆靠近")
            "back-extension" -> PoseAction(id, "罗马椅背伸", FormRule.Framing, "从髋部折叠，抬起至躯干与腿对齐")
            "hip-thrust" -> PoseAction(id, "器械臀推", FormRule.HipThrust)
            "hip-abduction" -> PoseAction(id, "坐姿髋外展", FormRule.Framing, "稳住骨盆，用髋外侧向两边推开靠垫")
            "hip-adduction" -> PoseAction(id, "坐姿髋内收", FormRule.Framing, "大腿内侧发力，缓慢把双膝带向中间")
            "seated-leg-curl" -> PoseAction(id, "坐姿腿弯举", FormRule.SeatedCurl)
            "seated-calf-raise" -> PoseAction(id, "坐姿提踵", FormRule.Framing, "前脚掌压稳踏板，抬脚跟顶起膝垫")
            "cable-pushdown" -> PoseAction(id, "直杆绳索下压", FormRule.PushDown)
            "cable-curl" -> PoseAction(id, "低位绳索弯举", FormRule.Curl)
            "seated-cable-row" -> PoseAction(id, "窄握坐姿绳索划船", FormRule.SeatedRow)
            "dip" -> PoseAction(id, "双杠臂屈伸", FormRule.Dip)
            "ab-rollout" -> PoseAction(id, "跪姿健腹轮前滚", FormRule.Framing, "保持腰背稳定，让轮子向前，收紧躯干再拉回")
            "db-shoulder-press" -> PoseAction(id, "站姿哑铃推肩", FormRule.OverheadPress)
            "db-front-raise" -> PoseAction(id, "哑铃前平举", FormRule.FrontRaise)
            "bar-front-raise" -> PoseAction(id, "杠铃前平举", FormRule.FrontRaise)
            "rear-fly" -> PoseAction(id, "俯身哑铃反向飞鸟", FormRule.Framing, "俯身不变，让双肘带动上臂向外展开")
            "triceps-kickback" -> PoseAction(id, "俯身哑铃臂屈伸", FormRule.Kickback)
            "db-row" -> PoseAction(id, "哑铃俯身划船", FormRule.Framing, "稳住躯干，把手肘拉向身体后方")
            "db-shrug" -> PoseAction(id, "哑铃耸肩", FormRule.Framing, "手臂自然伸展，让肩膀垂直抬起")
            "smith-shrug" -> PoseAction(id, "史密斯机耸肩", FormRule.Framing, "沿导轨向上耸肩，保持肘部角度")
            "reverse-curl" -> PoseAction(id, "杠铃反向弯举", FormRule.Curl)
            "ez-curl" -> PoseAction(id, "EZ 杠弯举", FormRule.Curl)
            "romanian-deadlift" -> PoseAction(id, "杠铃罗马尼亚硬拉", FormRule.Framing, "髋部向后送，杠铃沿腿前侧下降")
            "decline-push-up" -> PoseAction(id, "下斜俯卧撑", FormRule.PushUp)
            "band-bridge" -> PoseAction(id, "弹力带臀桥", FormRule.Bridge)
            "crunch" -> PoseAction(id, "仰卧卷腹", FormRule.Framing, "肋骨向骨盆靠近，双肩缓慢卷离垫面")
            "pull-up" -> PoseAction(id, "正握引体向上", FormRule.PullUp)
            "chin-up" -> PoseAction(id, "反握引体向上", FormRule.PullUp)
            "skullcrusher" -> PoseAction(id, "仰卧哑铃臂屈伸", FormRule.LyingExtension)
            "box-squat" -> PoseAction(id, "箱式深蹲", FormRule.Squat)
            else -> PoseAction(id,"自由训练",FormRule.Framing,FormRule.Framing.cue)
        }
        val Squat = forId("squat")
        val PushUp = forId("push-up")
        val Curl = forId("biceps-curl")
        val Plank = forId("plank")
        val entries = listOf(Squat,PushUp,Curl,Plank)
    }
}

internal fun actionFor(id:String):PoseAction = PoseAction.forId(id)
internal data class PoseReading(
    val stage: String = "等待入镜",
    val message: String = "请保持单人入镜",
    val reps: Int = 0,
    val heldMs: Long = 0,
    val degrees: Int? = null,
    val side: Int? = null,
    val caution: Boolean = false,
    val pairedView: Boolean = false,
)

/** Pixel-space included angle. Normalize only by lengths to preserve the camera aspect ratio. */
internal fun poseAngle(a: PosePoint, b: PosePoint, c: PosePoint): Double? {
    val size = a.distance(b).toDouble() * c.distance(b)
    if (!size.isFinite() || size < 1e-6) return null
    val dot = (a.x-b.x).toDouble()*(c.x-b.x)+(a.y-b.y).toDouble()*(c.y-b.y)
    return Math.toDegrees(acos((dot / size).coerceIn(-1.0,1.0)))
}

/**
 * Shoulder / elbow overlap can make a side-view arm look straighter than it is.
 * For ambiguous flexion, require coordinated trunk lowering relative to BOTH fixed
 * supports. All distances are normalized to torso length, not camera pixels.
 */
private class SupportHeight(shoulder:PosePoint,hip:PosePoint,wrist:PosePoint,ankle:PosePoint) {
    val torso = shoulder.distance(hip)
    val height = (wrist.y-shoulder.y)/torso
    val hipLift = (ankle.y-hip.y)/torso
    val span = abs(ankle.x-wrist.x)/torso
    val slope = (ankle.y-wrist.y)/torso

    fun loweredFrom(top:SupportHeight):Boolean =
        top.height >= .65f && torso/top.torso in .80f..1.25f &&
        abs(top.span-span) < .42f && abs(top.slope-slope) < .25f &&
        height < top.height*.75f && top.hipLift-hipLift > .12f
}

/**
 * Hysteresis and time gates are counting heuristics, never an assessment of safe range.
 * Reference positions: ACE bodyweight squat / push-up / front plank; Mayo Clinic biceps curl.
 * The landmark graph is not retained after the current frame.
 */
internal class PoseCounter(
    val action: PoseAction, initialReps: Int = 0, initialMillis: Long = 0L,
) {
    private enum class Phase { FindStart, Ready, Bent }
    private var phase = Phase.FindStart
    private var initialArm:Double?=null
    private var initialTilt:Double?=null
    private var firstSeen: Long? = null
    private var movingSince: Long? = null
    private var lastGood: Long? = null
    private var lastTick: Long? = null
    private var previousHold: Long? = null
    private var pairedCurl = false
    private var squatBase: SquatProjection? = null
    private var top: SupportHeight? = null
    private var side: Int? = null
    private var reps = initialReps
    private var millis = initialMillis
    private var hintUntil = 0L
    private var hint = ""

    fun pause() {
        initialArm=null;initialTilt=null
        firstSeen = null
        movingSince = null
        previousHold = null
        pairedCurl = false
        squatBase = null
        top = null
        lastGood = null
        lastTick = null
        phase = Phase.FindStart
        side = null
        hintUntil = 0L
    }

    private fun missed(message: String): PoseReading {
        firstSeen = null
        previousHold = null
        return PoseReading("等待入镜",message,reps,millis,caution=true)
    }

    fun update(points: Map<Int,PosePoint>, width: Int, height: Int, at: Long): PoseReading {
        if (at < (lastTick ?: at) || at - (lastGood ?: at) > 500L) pause()
        lastTick = at
        if (width <= 0 || height <= 0 || points.isEmpty()) return missed("未检测到人，请保持单人入镜")
        val required = action.landmarks
        fun visible(index: Int) = points[index]?.visible(width,height) == true
        val candidates = listOf(0,1).filter { delta -> required.all { visible(it+delta) } }
        if (action == PoseAction.Squat && side == null) {
            val projection = if (candidates.size == 2) SquatProjection.from(points,width,height) else null
            pairedSquat(projection,at)?.let { return it }
        }
        if (action == PoseAction.Curl && side == null) {
            if (candidates.size == 2 && frontFacing(points)) return frontCurl(points,width,height,at)
            if (pairedCurl) return missed("请正对镜头，让两侧手臂同时入镜。")
        }
        val chosen = if (side != null) side?.takeIf { it in candidates } else {
            candidates.maxByOrNull { delta -> required.sumOf { points.getValue(it+delta).confidence.toDouble() } }
        } ?: return missed("关节被遮挡或超出画面，请调整机位")
        fun point(id:Int) = points.getValue(id+chosen)
        val shoulder = point(SHOULDER)
        val hip = point(HIP)
        val torso = shoulder.distance(hip)
        val minLength = minOf(width,height)*0.038f
        // The last wrist may overlap the hip at rest. Test actual bone links
        // rather than adjacent entries in the list of required joints.
        fun validSide(delta:Int):Boolean {
            fun length(a:Int,b:Int) = points.getValue(a+delta).distance(points.getValue(b+delta))
            if(length(SHOULDER,HIP)<minLength*2.4f) return false
            if(ELBOW in required && length(SHOULDER,ELBOW)<minLength) return false
            if(WRIST in required && length(ELBOW,WRIST)<minLength) return false
            if(KNEE in required && length(HIP,KNEE)<minLength) return false
            return ANKLE !in required || length(KNEE,ANKLE)>=minLength
        }
        if(!validSide(chosen)) return missed("身体太小或关节重叠，请调整距离")
        val rule = action.rule
        if (!action.hasRules) {
            lastGood=at;side=chosen
            return PoseReading("仅取景",action.cue,side=chosen)
        }
        if (action.needsBothArms) {
            if(candidates.size != 2 || !validSide(1-chosen) || abs(points.getValue(SHOULDER).x - points.getValue(SHOULDER+1).x)<.38f*torso)
                return missed("请正对镜头，让两侧肩部、髋部和手臂同时入镜。")
        } else if (visible(HIP) && visible(HIP+1) && visible(SHOULDER) && visible(SHOULDER+1) &&
            points.getValue(HIP).distance(points.getValue(HIP+1)) > .35f*torso &&
            points.getValue(SHOULDER).distance(points.getValue(SHOULDER+1)) > .50f*torso) {
            return missed("请让身体侧面对准镜头")
        }
        val upper=hip.y-shoulder.y
        if (rule !in listOf(FormRule.Kickback,FormRule.LyingExtension,FormRule.Bridge,FormRule.HipThrust,
                FormRule.ProneCurl,FormRule.PushUp,FormRule.Plank) && upper < .32f*torso)
            return missed("请保持镜头水平，让肩和髋清晰入镜。")
        var correction:String?=null
        val joint:Double?
        var second:Double?=null
        var support:SupportHeight?=null
        fun starts(a:Double)=if(rule.start>rule.target)a>=rule.start else a<=rule.start
        fun finishes(a:Double)=if(rule.start>rule.target)a<=rule.target else a>=rule.target
        when(rule) {
            FormRule.Squat -> {
                val ankle=point(ANKLE)
                if(ankle.y-hip.y<.2f*torso) return missed("请让站立侧面的髋、膝、踝同时入镜。")
                joint=poseAngle(hip,point(KNEE),ankle)
                if(upper<.5f*torso) correction="躯干前倾较多，请检查髋和胸是否同步"
            }
            FormRule.Curl,FormRule.PushDown,FormRule.PreacherCurl,FormRule.ChestPress,
            FormRule.SeatedRow,FormRule.Dip,FormRule.FrontRaise,FormRule.Kickback,FormRule.LyingExtension -> {
                val elbow=point(ELBOW)
                val wrist=point(WRIST)
                val arm=poseAngle(shoulder,elbow,wrist) ?: return missed("请露出整条手臂。")
                val upperArm=poseAngle(hip,shoulder,elbow) ?: return missed("请露出近侧肩和肘。")
                joint=if(rule==FormRule.FrontRaise)upperArm else arm
                val tilt=Math.toDegrees(kotlin.math.atan2((shoulder.x-hip.x).toDouble(),upper.toDouble()))
                when(rule) {
                    FormRule.Curl,FormRule.PushDown -> {
                        if(upper<.65f*torso) return missed("请侧身站稳，保持镜头水平。")
                        if(upperArm>35)correction="上臂偏离躯干。保持上臂靠近身体，控制肘部屈伸。"
                    }
                    FormRule.PreacherCurl -> if(initialArm?.let{abs(upperArm-it)>22}==true) {
                        correction="上臂角度变化较大，检查上臂是否贴稳斜垫。"
                    }
                    FormRule.SeatedRow,FormRule.ChestPress -> {
                        if(abs(wrist.y-shoulder.y)>torso*(if(rule==FormRule.ChestPress).52f else 1f))
                            return missed("请露出手腕和握把，身体侧面朝向镜头。")
                        if(initialTilt?.let{abs(tilt-it)>18}==true)
                            correction="躯干角度变化较大，请坐稳，避免前后摆动。"
                        if(rule==FormRule.ChestPress && abs(wrist.y-shoulder.y)>.38f*torso)
                            correction="握把偏离胸部高度。检查座位高度与手腕位置。"
                        if(arm>=145 && abs(wrist.x-shoulder.x)<torso*.50f)
                            return missed("请从侧面拍摄整条手臂，避免肩肘重叠。")
                    }
                    FormRule.Dip -> {
                        if(wrist.y<=shoulder.y+.25f*torso)return missed("请让双手与支撑位置入镜。")
                        if(initialTilt?.let{abs(tilt-it)>24}==true)correction="身体摆动较大，尝试稳定躯干再屈肘。"
                    }
                    FormRule.FrontRaise -> when {
                        upper<torso*.9f ->correction="上身倾斜较多，保持站稳，避免摆动借力。"
                        arm<125 ->correction="手肘弯曲较多，请保持轻微屈肘。"
                        joint>113 ->correction="上臂明显高于肩部，尝试在肩部附近还原。"
                    }
                    FormRule.Kickback -> {
                        if(abs(shoulder.x-hip.x)<torso*.53f)return missed("请从侧面拍到俯身后的肩、肘和髋。")
                        if(upperArm>35)correction="上臂偏离躯干较多。稳住上臂再伸肘。"
                    }
                    FormRule.LyingExtension -> {
                        if(abs(shoulder.x-hip.x)<torso*.8f)return missed("请从侧面拍到仰卧时的肩、髋和手臂。")
                        if(shoulder.y-elbow.y<torso*.18f || abs(elbow.x-shoulder.x)>torso*.30f)
                            correction="上臂偏离起始位置，保持上臂稳定再屈肘。"
                    }
                    else -> Unit
                }
                if(correction==null && initialTilt==null && starts(joint)){initialTilt=tilt;initialArm=upperArm}
            }
            FormRule.SideRaise,FormRule.LateralMachine,FormRule.OverheadPress,FormRule.PullUp,FormRule.PullDown -> {
                fun opposite(id:Int)=points.getValue(id+1-chosen)
                val elbow=point(ELBOW)
                val shoulderB=opposite(SHOULDER)
                val elbowB=opposite(ELBOW)
                val hipB=opposite(HIP)
                val lean=abs(shoulder.x+shoulderB.x-hip.x-hipB.x)/2
                if(lean>torso*.29f)correction="上身偏向一侧。先稳住躯干再继续。"
                if(rule==FormRule.SideRaise || rule==FormRule.LateralMachine) {
                    joint=poseAngle(hip,shoulder,elbow)
                    second=poseAngle(hipB,shoulderB,elbowB)
                    if(rule==FormRule.SideRaise && minOf(poseAngle(shoulder,elbow,point(WRIST))?:0.0,
                            poseAngle(shoulderB,elbowB,opposite(WRIST))?:0.0)<125)
                        correction="手肘弯曲较多，请保持轻微屈肘。"
                    if(maxOf(joint?:0.0,second?:0.0)>113)correction="上臂明显高于肩部，尝试在肩部附近还原。"
                } else {
                    val wrist=point(WRIST)
                    val wristB=opposite(WRIST)
                    if(wrist.y>=elbow.y || wristB.y>=elbowB.y)
                        return missed("请正对镜头，露出双肘与上方的双手。")
                    joint=poseAngle(shoulder,elbow,wrist)
                    second=poseAngle(shoulderB,elbowB,wristB)
                    if((joint?:0.0)>=145 && (shoulder.y-wrist.y<torso*.5f || shoulderB.y-wristB.y<torso*.5f))
                        return missed("双手上举时需要完整入镜，请留出头顶空间。")
                }
                if(second==null || joint==null)return missed("请让双臂完整入镜。")
                if(abs(joint-second)>31)correction="两侧手臂不同步。请正对镜头，控制两侧速度。"
            }
            FormRule.LegExtension,FormRule.SeatedCurl,FormRule.ProneCurl,FormRule.Bridge,FormRule.HipThrust -> {
                val knee=point(KNEE)
                val ankle=point(ANKLE)
                val leg=poseAngle(hip,knee,ankle)?:return missed("请露出近侧髋膝踝。")
                when(rule) {
                    FormRule.Bridge,FormRule.HipThrust -> {
                        if(abs(knee.x-shoulder.x)<torso*.85f || ankle.y<=knee.y+torso*.2f)
                            return missed("请侧面拍到肩和脚的支撑点。")
                        joint=poseAngle(shoulder,hip,knee)
                        val axis=shoulder.y+(knee.y-shoulder.y)*(hip.x-shoulder.x)/(knee.x-shoulder.x)
                        if(hip.y<axis-torso*.13f)correction="髋部高出肩膝连线较多，请减小抬髋幅度。"
                        if(leg>150)correction="请检查屈膝支撑位置，让双脚踩稳。"
                    }
                    FormRule.ProneCurl -> {
                        if(abs(shoulder.x-hip.x)<torso*.8f)return missed("请侧面拍到俯卧时的躯干与小腿。")
                        joint=leg
                        if(abs(hip.y-knee.y)>torso*.4f)correction="大腿倾斜较多，请检查髋部是否贴稳垫面。"
                    }
                    else -> {
                        if(abs(knee.x-hip.x)<torso*.36f || upper<=torso*.6f)
                            return missed("请正侧面拍摄坐姿，露出近侧大腿和小腿。")
                        joint=leg
                        if(abs(hip.y-knee.y)>torso*.33f)correction="大腿倾斜较多，请检查是否坐稳、腿部是否贴好靠垫。"
                    }
                }
            }
            FormRule.PushUp,FormRule.Plank -> {
                val ankle=point(ANKLE)
                val elbow=point(ELBOW)
                val inclined=rule==FormRule.PushUp && action!=PoseAction.PushUp
                if(abs(ankle.x-shoulder.x)<torso*(if(inclined)1.2f else 1.35f) ||
                    abs(ankle.y-shoulder.y)>abs(ankle.x-shoulder.x)*(if(inclined)1.25f else .65f))
                    return missed("请横向展示全身，确保肩膀到脚踝都在画面内")
                val hipAngle=poseAngle(shoulder,hip,ankle)?:return missed("请让肩、髋和踝清晰可见")
                val lineY=shoulder.y+(ankle.y-shoulder.y)*(hip.x-shoulder.x)/(ankle.x-shoulder.x)
                if(hipAngle<160)correction=if(hip.y<lineY)"髋部偏高，尝试让身体保持一条直线"
                    else "髋部偏低，保持躯干稳定，避免塌腰"
                val armAngle=poseAngle(shoulder,elbow,point(WRIST))
                if((poseAngle(hip,point(KNEE),ankle)?:0.0)<145)correction="膝部弯曲，请检查腿部姿势"
                if(action==PoseAction.Plank) {
                    joint=hipAngle
                    if(elbow.y-shoulder.y<.2f*torso || abs(elbow.x-shoulder.x)>.35f*torso ||
                        armAngle==null || armAngle !in 50.0..135.0)
                        correction="让肘部靠近肩膀正下方，前臂支撑"
                } else {
                    if(point(WRIST).y<shoulder.y+torso*.12f)return missed("请让双手和肩膀清晰入镜")
                    joint=armAngle
                    support=SupportHeight(shoulder,hip,point(WRIST),ankle)
                }
            }
            FormRule.Framing -> return missed("请让全身入镜。")
        }
        val angle = joint ?: return missed("关节点重叠，暂时无法计算角度")
        if (correction != null) {
            firstSeen = null
            previousHold = null
            return PoseReading(if (action == PoseAction.Plank) "暂停计时" else "调整姿势",correction,
                reps,millis,angle.roundToInt(),chosen,caution=true)
        }
        lastGood = at
        side = chosen
        if (action == PoseAction.Plank) {
            val previous = previousHold
            if (previous != null) millis += (at - previous).coerceIn(0,350)
            previousHold = at
            return PoseReading("保持中","平稳呼吸，保持肩、髋、踝对齐",heldMs=millis,
                degrees=angle.roundToInt(),side=side)
        }
        val start = top
        val extended = starts(angle) && starts(second ?: angle) && (support == null ||
            support.height >= (start?.height?.times(.85f) ?: .65f))
        val bent = finishes(angle) && finishes(second ?: angle) || (support != null && start != null &&
            angle <= rule.start-15 && support.loweredFrom(start))
        return advance(extended,bent,at,support,chosen,((angle+(second?:angle))/2).roundToInt())
    }

    // For a curl towards the lens use both wrists relative to their
    // respective elbows. The projected elbow angle is unreliable here.
    private fun frontCurl(points:Map<Int,PosePoint>,width:Int,height:Int,at:Long):PoseReading {
        val a=points.getValue(SHOULDER); val b=points.getValue(SHOULDER+1)
        val h=points.getValue(HIP); val i=points.getValue(HIP+1)
        val e=points.getValue(ELBOW); val f=points.getValue(ELBOW+1)
        val w=points.getValue(WRIST); val v=points.getValue(WRIST+1)
        val length=(a.distance(h)+b.distance(i))/2
        if (length<=minOf(width,height)*.12f || minOf(h.y-a.y,i.y-b.y)<=length*.7f)
            return missed("请站稳，露出双肩和髋部。")
        if (minOf(e.y-a.y,f.y-b.y)<=length*.26f || maxOf(abs(a.x-e.x),abs(b.x-f.x))>=length*.4f)
            return missed("请让两侧肘部保持在肩下。")
        pairedCurl = true
        val down=minOf(w.y-e.y,v.y-f.y)>.24f*length
        val up=maxOf(w.y-e.y,v.y-f.y) < -.12f*length
        lastGood=at
        return advance(down,up,at,null,0,null)
    }

    // Front/oblique view: require the two hips and shoulders to move
    // together over planted feet. Never present a projected knee angle.
    private fun pairedSquat(now:SquatProjection?,at:Long):PoseReading? {
        if (now == null) {
            if (phase == Phase.FindStart) {
                squatBase = null
                firstSeen = null
                return null
            }
            return missed("请让两侧肩、髋、膝和脚踝都入镜。")
        }
        if (squatBase == null) {
            if (!now.standing) return null
            squatBase = now
            firstSeen = null
        }
        val base = squatBase ?: return null
        if (!now.isAligned(base)) {
            pause()
            return missed("请固定镜头，重新站稳。")
        }
        lastGood = at
        val up = now.standing && now.height >= 0.88f*base.height
        val down = now.leftHeight < base.leftHeight*0.76f &&
            now.rightHeight < base.rightHeight*0.76f &&
            now.shoulderHeight < base.shoulderHeight - base.height*0.18f
        if (phase == Phase.FindStart && !up) {
            pause()
            return missed("请先站稳。")
        }
        val result = advance(up,down,at,null,0,null)
        return if (phase == Phase.FindStart) PoseReading("准备","请站稳并保持全身入镜。",reps)
               else result
    }

    private fun advance(extended:Boolean,bent:Boolean,at:Long,support:SupportHeight?,chosen:Int,
                        degrees:Int?): PoseReading {
        val rule = action.rule
        val threshold = if (phase == Phase.Ready) bent else extended
        if (!threshold) firstSeen = null else if (firstSeen == null) firstSeen = at
        // Two samples suffice for short peaks. Keep the full return and
        // minimum cycle duration gates, including on a fast live stream.
        val dwell = if (pairedCurl || rule==FormRule.Bridge) 65L else 140L
        val stable = at - (firstSeen ?: at) >= dwell
        if (phase == Phase.Ready && !extended && movingSince == null) movingSince = at

        when {
            phase == Phase.FindStart && stable -> {
                phase = Phase.Ready
                top = support
                firstSeen = null
            }
            phase == Phase.Ready && stable -> {
                phase = Phase.Bent
                firstSeen = null
            }
            phase == Phase.Ready && extended && movingSince != null -> {
                if (at-movingSince!! >= 400L) {
                    hint = "幅度或停留时间未达到计数条件，请按舒适范围练习"
                    hintUntil = at+1300L
                }
                movingSince = null
            }
            phase == Phase.Bent && stable -> {
                val enough = at-(movingSince ?: at) >= 700L
                if (enough) reps++
                hint = if (enough) "已计入第 $reps 次" else "这次动作过快，未计数"
                hintUntil = at+1000L
                phase = Phase.Ready
                top = support
                movingSince = null
                firstSeen = null
            }
        }
        val stage = when (phase) {
            Phase.FindStart -> "准备"
            Phase.Ready -> if (movingSince == null) "起始位" else rule.going
            Phase.Bent -> rule.returning
        }
        val cue = when {
            pairedCurl -> if (phase==Phase.FindStart) "请先自然放低双手。" else "双臂同步计次。侧面拍摄可查看肘角。"
            squatBase != null -> "双侧计次中。侧面拍摄可查看膝角。"
            phase == Phase.FindStart -> action.firstHint
            else -> action.cue
        }
        return PoseReading(stage,if (at < hintUntil) hint else cue,
            reps,degrees=degrees,side=chosen,pairedView=squatBase!=null || pairedCurl)
    }
}

// At the bottom a projected thigh can become very short. Use both hips
// relative to the ankles and standing height instead of a projected angle.
private class SquatProjection(
    val leftHeight:Float, val rightHeight:Float, val shoulderHeight:Float,
    val leftFoot:PosePoint, val rightFoot:PosePoint, val standing:Boolean,
) {
    val height get() = (leftHeight+rightHeight)/2
    fun isAligned(base:SquatProjection):Boolean {
        // Both supports must remain planted even if the tracker swaps L/R.
        val direct=maxOf(leftFoot.distance(base.leftFoot),rightFoot.distance(base.rightFoot))
        val swapped=maxOf(leftFoot.distance(base.rightFoot),rightFoot.distance(base.leftFoot))
        return minOf(direct,swapped) < base.height*0.20f
    }

    companion object {
        // The caller has already checked visibility on both sides.
        fun from(points:Map<Int,PosePoint>,width:Int,height:Int):SquatProjection? {
            val s=points.getValue(SHOULDER); val t=points.getValue(SHOULDER+1)
            val h=points.getValue(HIP); val i=points.getValue(HIP+1)
            val k=points.getValue(KNEE); val l=points.getValue(KNEE+1)
            val a=points.getValue(ANKLE); val b=points.getValue(ANKLE+1)
            val torso=(s.distance(h)+t.distance(i))/2
            if (torso<=minOf(width,height)*0.055f ||
                minOf(h.y-s.y,i.y-t.y)<=torso*0.32f || minOf(a.y-k.y,b.y-l.y)<=torso*0.18f ||
                abs(a.x-b.x)<=torso*0.18f || abs(h.x-i.x)<=torso*0.14f) return null
            val upright=torso>minOf(width,height)*0.09f && minOf(a.y-h.y,b.y-i.y)>torso*1.05f &&
                minOf(k.y-h.y,l.y-i.y)>torso*0.38f &&
                minOf(poseAngle(h,k,a) ?: 0.0,poseAngle(i,l,b) ?: 0.0)>140
            return SquatProjection(a.y-h.y,b.y-i.y,(a.y-s.y+b.y-t.y)/2,a,b,upright)
        }
    }
}

private fun frontFacing(points:Map<Int,PosePoint>):Boolean {
    val a=points[SHOULDER] ?: return false
    val b=points[SHOULDER+1] ?: return false
    val h=points[HIP] ?: return false
    val i=points[HIP+1] ?: return false
    val length=(a.distance(h)+b.distance(i))/2
    return abs(a.x-b.x)>length*.50f && abs(h.x-i.x)>length*.25f
}

/** Positioning before capture, independent of the repetition counter. */
internal fun setupHint(action:PoseAction,points:Map<Int,PosePoint>,width:Int,height:Int):String? {
    val enter="请走到镜头前，保持单人入镜。"
    if (width<=0 || height<=0) return enter
    val sides = (0..1).map { offset ->
        action.landmarks.mapNotNull { id ->
            points[id+offset]?.takeIf { it.visible(width,height) }?.let { id to it }
        }.toMap()
    }
    val best=sides.maxBy { it.size }
    if (best.isEmpty()) return enter
    val paired=action.needsBothArms || ((action==PoseAction.Squat || action==PoseAction.Curl) &&
        sides.all { SHOULDER in it && HIP in it } && frontFacing(points))
    val chosen = if (paired) sides else listOf(best)
    val joints = chosen.flatMap { it.values }
    val floor = when (action.rule) {
        FormRule.Plank, FormRule.PushUp, FormRule.Bridge, FormRule.HipThrust,
        FormRule.LyingExtension, FormRule.ProneCurl -> true
        else -> false
    }
    val farther=if (floor) "请把手机放远一些" else "请后退一点"
    if (joints.any { it.x<width*.04f || it.x>width*.96f }) return "身体靠近画面边缘，往画面中间移一点。"
    if (joints.any { it.y<height*.045f || it.y>height*.955f }) return farther+"，上下留出活动空间。"
    if (ANKLE in action.landmarks && chosen.any { ANKLE !in it }) return farther+"，让脚踝也进入画面。"
    if (SHOULDER !in best || HIP !in best) return farther+"，让肩膀和髋部同时入镜。"
    if (chosen.any { it.size<action.landmarks.size }) {
        if (WRIST in action.landmarks && chosen.any { WRIST !in it }) return "请让手腕入镜，别让器械挡住手臂。"
        return if (action.needsBothArms) "请正对镜头，露出两侧手臂。" else "请调整机位，露出同一侧的关节。"
    }
    val torso=best.getValue(SHOULDER).distance(best.getValue(HIP))
    if (torso<maxOf(width,height)*.085f) return "离镜头有点远，请靠近一些。"
    if (torso>minOf(width,height)*.68f) return farther+"，给动作留出空间。"
    if (action.needsBothArms && abs(sides[0].getValue(SHOULDER).x-sides[1].getValue(SHOULDER).x)<torso*.38f)
        return "请正对镜头，露出两侧手臂。"
    return null
}
