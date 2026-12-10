sub init()
    m.rig = m.top.findNode("rig")
    m.swimAnim = m.top.findNode("swimAnim")
    m.tailAnim = m.top.findNode("tailAnim")
    m.tailClock = CreateObject("roTimespan")
    m.tailPhase = 0.0
    m.tailPeriod = 0.0
    m.tailPaused = true
    m.finPaused = true
    m.turnAnim = m.top.findNode("turnAnim")
    m.turnInterp = m.top.findNode("turnInterp")
    m.turnRoll = m.top.findNode("turnRoll")
    m.turnLift = m.top.findNode("turnLift")
    m.turnSwap = m.top.createChild("Timer")
    m.turnSwap.repeat = false
    m.turnSwap.observeField("fire", "onTurnSwap")
    m.turnSwapTo = -1
    m.tailDefer = m.top.createChild("Timer")
    m.tailDefer.repeat = true
    m.tailDefer.duration = 2.0
    m.tailDefer.observeField("fire", "onTailDefer")
    m.tailStill = false
    m.stillArmed = false
    m.stillSpeed = -1.0
    m.stillTimer = m.top.createChild("Timer")
    m.stillTimer.repeat = false
    m.stillTimer.observeField("fire", "onStillTimer")
    m.slowClock = CreateObject("roTimespan")
    m.slowSpeed = -1.0
    m.lastTailSpeed = 0.0
    ' Set 0 draws the rig's layers as authored, set 1 its pre-mirrored layers.
    m.sets = [
        fishFindSet("base", "body", "tail", "fin", "tailInterp", "finInterp", "baseFade", "baseTailLag", "tailWrap", "tailSway"),
        fishFindSet("mirrored", "mBody", "mTail", "mFin", "mTailInterp", "mFinInterp", "mirroredFade", "mirroredTailLag", "mTailWrap", "mTailSway")
    ]

    ' Interpolators resolve their target by node id, so each instance renames its rig
    ' nodes to ids that are unique across the scene.
    if not m.global.hasField("fishSerial") then m.global.addFields({ fishSerial: 0 })
    serial = m.global.fishSerial + 1
    m.global.fishSerial = serial
    prefix = "fish" + serial.toStr() + "_"
    m.prefix = prefix
    m.rig.id = prefix + "rig"
    for each set in m.sets
        set.group.id = prefix + set.name
        set.body.id = prefix + set.name + "_body"
        set.tail.id = prefix + set.name + "_tail"
        set.tailWrap.id = prefix + set.name + "_tailWrap"
        set.fin.id = prefix + set.name + "_fin"
        set.tailInterp.fieldToInterp = [set.tail.id + ".rotation"]
        set.finInterp.fieldToInterp = [set.fin.id + ".rotation"]
        set.fade.fieldToInterp = [set.group.id + ".opacity"]
        set.tailLag.fieldToInterp = [set.tail.id + ".scale"]
        set.tailSway.fieldToInterp = [set.tailWrap.id + ".scale"]
    end for
    m.turnInterp.fieldToInterp = [m.rig.id + ".scale"]
    m.turnRoll.fieldToInterp = [m.rig.id + ".rotation"]
    m.turnLift.fieldToInterp = [m.rig.id + ".translation"]

    ' Turn shape: narrowest width (a fish seen head-on keeps its thickness), pitch at
    ' the swap in radians, and rise as a fraction of body height. The duration varies
    ' per fish so neighbours and school members do not turn in lockstep.
    ' Tail beat in depth: the Poster keeps tailRotKeep of the rig's swing_deg, and the tail
    ' shortens to 1 - tailDepth at each swing extreme (pointing toward or away from the viewer).
    m.tailRotKeep = 0.3
    m.tailDepth = 0.5
    m.turnNarrow = 0.22
    m.turnPitch = 0.14
    m.turnRise = 0.08
    m.serial = serial
    fishApplyTurnDuration()
    m.bodyHeight = 0.0
    m.artFacing = 1
    m.shownFacing = 1
    m.loaded = false
    m.blinkAnim = invalid
    m.nightOnly = false
    m.turnAnim.observeField("state", "onTurnState")
end sub

sub fishApplyTurnDuration()
    if m.turnAnim <> invalid and m.serial <> invalid then m.turnAnim.duration = fishGentleTurnDuration(m.serial, m.top.gentleMotion)
end sub

function fishFindSet(name as string, body as string, tail as string, fin as string, tailInterp as string, finInterp as string, fade as string, tailLag as string, tailWrap as string, tailSway as string) as object
    return {
        name: name,
        group: m.top.findNode(name),
        body: m.top.findNode(body),
        tail: m.top.findNode(tail),
        tailDrive: m.top.findNode(tail),
        tailWrap: m.top.findNode(tailWrap),
        tailSway: m.top.findNode(tailSway),
        fin: m.top.findNode(fin),
        tailInterp: m.top.findNode(tailInterp),
        finInterp: m.top.findNode(finInterp),
        fade: m.top.findNode(fade),
        tailLag: m.top.findNode(tailLag),
        extras: [],
        glow: invalid
    }
end function

sub onSpeciesChanged()
    name = m.top.species
    spec = fishReadJson("pkg:/config/species/" + name + ".json")
    rig = fishReadJson("pkg:/config/species/" + name + ".rig.json")
    if spec = invalid or rig = invalid then
        print "Fish ERROR: cannot read rig data for species '"; name; "'"
        return
    end if
    if rig.mirrored = invalid then
        print "Fish ERROR: rig for species '"; name; "' has no mirrored set (rerun make art)"
        return
    end if

    ' Art drawn facing left shows the mirrored set when facing right.
    m.artFacing = 1
    if spec.facing = "left" then m.artFacing = -1

    m.turnAnim.control = "stop"
    m.turnSwap.control = "stop"
    m.turnSwapTo = -1
    m.tailAnim.control = "stop"
    for each set in m.sets
        fishStopPoseSide(set)
    end for
    m.tailPhase = 0.0
    m.tailPeriod = 0.0
    m.tailPaused = true
    fishLoadSet(m.sets[0], rig.layers, rig.extra_layers, rig.draw_order)
    fishLoadSet(m.sets[1], rig.mirrored.layers, rig.mirrored.extra_layers, rig.draw_order)
    m.rig.scaleRotateCenter = rig.mirror_center
    m.rig.scale = [1.0, 1.0]
    m.rig.rotation = 0.0
    m.rig.translation = [0.0, 0.0]
    m.bodyHeight = rig.layers.body.height
    m.shownFacing = fishSign(m.top.facing)
    fishShowSet(fishSetFor(m.shownFacing))
    m.top.turning = false
    m.loaded = true
    fishStartSwim()
    if m.top.enableGlow then fishBuildGlow(spec.night, rig)
end sub

' The light organ (species json "night"): one glow Poster per set at the rig's
' glow.center, appended last so it draws over the fin, plus one repeating blink
' Animation driving both, keys from glowBlinkPlan. The Animation sits on the Fish so
' its interpolators find the Posters in its parent's subtree.
sub fishBuildGlow(night as dynamic, rig as object)
    m.nightOnly = false
    if type(night) <> "roAssociativeArray" or rig.glow = invalid or rig.mirrored.glow = invalid then
        for each set in m.sets
            if set.glow <> invalid then set.glow.visible = false
        end for
        if m.blinkAnim <> invalid then m.blinkAnim.control = "stop"
        fishApplyNight()
        return
    end if
    size = night.size
    centers = [rig.glow.center, rig.mirrored.glow.center]
    for i = 0 to m.sets.count() - 1
        set = m.sets[i]
        if set.glow = invalid then
            set.glow = set.group.createChild("Poster")
            set.glow.id = "night" + m.prefix + set.name + "_organ"
        end if
        set.glow.uri = night.uri
        set.glow.width = size[0]
        set.glow.height = size[1]
        set.glow.translation = [centers[i][0] - size[0] / 2.0, centers[i][1] - size[1] / 2.0]
        set.glow.visible = true
    end for

    seed = m.top.blinkSeed
    if seed = 0 then seed = m.serial * 7919 + 1
    plan = glowBlinkPlan(night, prngNew(seed))
    plan = glowRotatePlan(plan, plan.phase)
    freeze = 0.0
    if m.global.hasField("previewFreeze") then freeze = m.global.previewFreeze
    if freeze > 0 then
        for each set in m.sets
            set.glow.opacity = glowBlinkAt(plan, freeze)
        end for
    else
        if m.blinkAnim = invalid then
            m.blinkAnim = m.top.createChild("Animation")
            m.blinkAnim.id = m.prefix + "blink"
            m.blinkAnim.repeat = true
            m.blinkAnim.easeFunction = "linear"
            for each set in m.sets
                interp = m.blinkAnim.createChild("FloatFieldInterpolator")
                interp.fieldToInterp = [set.glow.id + ".opacity"]
            end for
        end if
        m.blinkAnim.control = "stop"
        m.blinkAnim.duration = plan.duration
        for i = 0 to m.blinkAnim.getChildCount() - 1
            interp = m.blinkAnim.getChild(i)
            interp.key = plan.keys
            interp.keyValue = plan.values
        end for
        m.blinkAnim.control = "start"
    end if

    m.nightOnly = (night.nightOnly = true)
    if m.nightOnly then
        if not m.global.hasField("nightLevel") then m.global.addFields({ nightLevel: 0.0 })
        m.global.observeField("nightLevel", "onNightLevel")
    end if
    fishApplyNight()
end sub

sub onNightLevel()
    started = motionTraceBegin()
    onNightLevelTraced()
    motionTraceEnd("Fish lighting", started)
end sub

sub onNightLevelTraced()
    fishApplyNight()
end sub

' A nightOnly fish shows only at night (glowNightShow); other fish are untouched.
sub fishApplyNight()
    if not m.nightOnly then return
    show = glowNightShow(m.global.nightLevel)
    m.top.visible = show.visible
    m.top.opacity = show.opacity
end sub

sub onPausedChanged()
    if not m.loaded then return
    finAction = fishBeatPauseAction(m.finPaused, m.top.paused)
    if finAction <> "" then
        m.swimAnim.control = finAction
        m.finPaused = m.top.paused
    end if
    tailAction = fishBeatPauseAction(m.tailPaused, fishTailWantPaused())
    if tailAction = "pause" then
        m.tailPhase = fishCurrentTailPhase()
        m.tailPaused = true
        fishSetTailPause("pause")
    else if tailAction = "resume" then
        m.tailClock.mark()
        m.tailPaused = false
        fishSetTailPause("resume")
    end if
end sub

sub fishSetTailPause(action as string)
    if m.sets[0].poseAnim = invalid then
        m.tailAnim.control = action
    else
        for each set in m.sets
            if set.posePlaying = true then set.poseAnim.control = action
        end for
    end if
end sub

sub onSwimSpeedChanged()
    if m.loaded then fishStartSwim()
end sub

sub onTailSpeedChanged()
    if m.loaded then fishRetimeTail()
end sub

' The set index that shows `facing` (1 right, -1 left).
function fishSetFor(facing as integer) as integer
    if facing * m.artFacing > 0 then return 0
    return 1
end function

' The set drawn now: the one more than half opaque.
function fishDrawnSet() as integer
    if m.sets[1].group.opacity >= 0.5 then return 1
    return 0
end function

sub fishShowSet(index as integer)
    for i = 0 to m.sets.count() - 1
        m.sets[i].group.visible = (i = index)
        if i = index then
            m.sets[i].group.opacity = 1.0
        else
            m.sets[i].group.opacity = 0.0
            fishStopPoseSide(m.sets[i])
        end if
    end for
end sub

' Turns about mirror_center in one Animation, sampled at the fractions of fishTurnKeys():
' scale.x narrows to turnNarrow and widens back with a slight overshoot, scale.y swells a
' little as the fish rolls its bulk toward the viewer, the rig pitches nose-up into the
' turn and comes out nose-down (rotation keeps one sign, so the new art leaves the swap
' tilted the other way), and it rises by turnRise of its height. The art crossfades across
' the narrowest frame: the incoming set fades in under or over the outgoing one, then the
' outgoing one fades, so coverage never dips. Everything rides the same Animation as the
' scale, so the swap lands on the render thread and seeks correctly under ?freeze; a second
' Animation chained from a state observer would land a frame late.
sub onFacingChanged()
    if not m.loaded then return
    target = fishSign(m.top.facing)
    if target = m.shownFacing then return
    m.shownFacing = target
    want = fishSetFor(target)
    if m.top.instantTurn then
        fishFlipInstantly(want)
        return
    end if
    m.turnAnim.control = "stop"
    m.turnSwap.control = "stop"
    m.turnSwapTo = -1
    drawn = fishDrawnSet()
    other = 1 - drawn
    s = m.rig.scale
    r = m.rig.rotation
    t = m.rig.translation
    if drawn = want then
        ' Reversed before the swap: settle back to rest with the same art.
        fishSetKeys(m.turnInterp, [0.0, 1.0], [[s[0], s[1]], [1.0, 1.0]])
        fishSetKeys(m.turnRoll, [0.0, 1.0], [r, 0.0])
        fishSetKeys(m.turnLift, [0.0, 1.0], [[t[0], t[1]], [0.0, 0.0]])
        fishSetKeys(m.sets[drawn].fade, [0.0, 1.0], [1.0, 1.0])
        fishSetKeys(m.sets[other].fade, [0.0, 1.0], [0.0, 0.0])
        ts = m.sets[drawn].tailDrive.scale
        fishSetKeys(m.sets[drawn].tailLag, [0.0, 1.0], [[ts[0], ts[1]], [1.0, 1.0]])
        fishSetKeys(m.sets[other].tailLag, [0.0, 1.0], [[1.0, 1.0], [1.0, 1.0]])
        m.turnAnim.delay = 0
    else
        keys = fishTurnKeys()
        pitch = m.turnPitch
        if target > 0 then pitch = -pitch
        lift = -m.turnRise * m.bodyHeight
        scales = []
        rolls = []
        lifts = []
        outTail = []
        inTail = []
        for i = 0 to keys.count() - 1
            u = keys[i]
            arc = sin(3.14159265 * u)
            w = fishTurnWidth(u)
            scales.push([w, 1.0 + 0.04 * arc])
            rolls.push(pitch * arc)
            lifts.push([0.0, lift * arc])
            lag = fishTurnWidth(fishTailTime(u)) / w
            if u <= 0.5 then
                outTail.push([lag, 1.0])
                inTail.push([1.0, 1.0])
            else
                outTail.push([1.0, 1.0])
                inTail.push([lag, 1.0])
            end if
        end for
        ' A turn that starts mid-way (reversed after the swap) starts from where the rig is.
        scales[0] = [s[0], s[1]]
        rolls[0] = r
        lifts[0] = [t[0], t[1]]
        fishSetKeys(m.turnInterp, keys, scales)
        fishSetKeys(m.turnRoll, keys, rolls)
        fishSetKeys(m.turnLift, keys, lifts)
        fishSetKeys(m.sets[drawn].tailLag, keys, outTail)
        fishSetKeys(m.sets[other].tailLag, keys, inTail)
        m.turnAnim.delay = m.top.turnDelay
        fishSetKeys(m.sets[drawn].fade, [0.0, 1.0], [1.0, 1.0])
        fishSetKeys(m.sets[other].fade, [0.0, 1.0], [0.0, 0.0])
        ' Drawing both art sets through a crossfade stalls the whole tank on
        ' device; swap at the narrowest frame so only one set is ever drawn.
        m.turnSwapTo = want
        m.turnSwap.duration = m.top.turnDelay + 0.5 * m.turnAnim.duration
        m.turnSwap.control = "start"
    end if
    m.top.turning = true
    m.turnAnim.control = "start"
end sub

' Fish turning Off: swap to the other art at once, with the rig and both tails at rest.
sub fishFlipInstantly(want as integer)
    m.turnAnim.control = "stop"
    m.turnSwap.control = "stop"
    m.rig.scale = [1.0, 1.0]
    m.rig.rotation = 0.0
    m.rig.translation = [0.0, 0.0]
    for each set in m.sets
        set.tailDrive.scale = [1.0, 1.0]
    end for
    m.turnSwapTo = want
    onTurnSwap()
    m.top.turning = false
end sub

function fishTurnKeys() as object
    return [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
end function

' Width at fraction u: |cos| keeps the narrow phase brief (a V at the swap, eased at the
' ends), floored at turnNarrow, overshooting 1.0 slightly around u 0.9 as the body straightens.
function fishTurnWidth(u as float) as float
    c = cos(3.14159265 * u)
    if c < 0 then c = -c
    w = m.turnNarrow + (1.0 - m.turnNarrow) * c
    if u > 0.5 and u < 1.0 then w = w + 0.08 * sin(3.14159265 * (u - 0.5) * 2.0)
    return w
end function

' The tail's own clock through the turn: it holds broadside while the body narrows
' (behind u before the swap) and stays foreshortened while the body widens again
' (behind u after it), meeting u at 0, 0.5 and 1. Its scale.x is the rig width at that
' clock over the rig width now, about its joint pivot, so it stays attached.
function fishTailTime(u as float) as float
    if u <= 0.5 then return 0.5 * (u / 0.5) ^ 1.6
    return 0.5 + 0.5 * ((u - 0.5) / 0.5) ^ 1.6
end function

sub fishSetKeys(interp as object, keys as object, values as object)
    interp.key = keys
    interp.keyValue = values
end sub

sub onTurnSwap()
    want = m.turnSwapTo
    if want < 0 then return
    m.turnSwapTo = -1
    if m.slowSpeed >= 0 and m.tailPeriod > 0 then
        fishSlowUpdate()
        p = fishBeatTailPeriod(m.slowSpeed)
        if fishBeatShouldRetime(m.tailPeriod, p) then
            m.tailPhase = fishCurrentTailPhase()
            m.tailPeriod = p
            m.top.tailAppliedPeriod = p
            m.tailClock.mark()
            m.tailPaused = fishTailWantPaused()
        end if
    end if
    fishStartPoseSide(m.sets[want], fishCurrentTailPhase())
    fishSetKeys(m.sets[want].fade, [0.0, 1.0], [1.0, 1.0])
    fishSetKeys(m.sets[1 - want].fade, [0.0, 1.0], [0.0, 0.0])
    fishShowSet(want)
end sub

' Hides the set that is not drawn once a turn has finished. A stale "stopped" from an
' interrupted turn finds the new turn's art not yet drawn and leaves both sets up.
sub onTurnState()
    started = motionTraceBegin()
    onTurnStateTraced()
    motionTraceEnd("Fish turn", started)
end sub

sub onTurnStateTraced()
    if m.turnAnim.state <> "stopped" then return
    drawn = fishDrawnSet()
    if drawn <> fishSetFor(m.shownFacing) or m.rig.scale[0] < 0.999 then return
    fishShowSet(drawn)
    m.top.turning = false
end sub

sub fishLoadSet(set as object, layers as object, extras as object, drawOrder as object)
    if m.morphSpecies = invalid then m.morphSpecies = fishMorphSpecies()
    morph = m.morphSpecies[m.top.species]
    if morph <> invalid then
        fishMountWholePoses(set, morph)
    else
        fishUnmountTailPoses(set)
        fishSetLayer(set.body, layers.body)
        fishSetLayer(set.tail, layers.tail)
        if layers.tail.pivot <> invalid then set.tailWrap.scaleRotateCenter = [layers.tail.offset[0] + layers.tail.pivot[0], layers.tail.offset[1] + layers.tail.pivot[1]]
    end if
    fishSetLayer(set.fin, layers.fin)
    fishBuildSwimKeys(set, layers.tail.swing_deg, layers.fin.swing_deg)
    fishBuildExtras(set, extras, drawOrder)
end sub

sub fishUnmountTailPoses(set as object)
    if set.poseRoot = invalid then return
    fishStopPoseSide(set)
    m.top.removeChild(set.poseAnim)
    set.poseAnim = invalid
    set.poseTracks = invalid
    set.posePosters = invalid
    set.group.removeChild(set.poseRoot)
    set.body.visible = true
    set.poseRoot = invalid
    set.tail.visible = true
    set.tailDrive = set.tail
    set.tailInterp.fieldToInterp = [set.tail.id + ".rotation"]
    set.tailLag.fieldToInterp = [set.tail.id + ".scale"]
end sub

' Continuous body and tail images. Native interpolation selects resident poses.
sub fishMountWholePoses(set as object, morph as object)
    if set.poseName <> m.top.species then fishUnmountTailPoses(set)
    if set.poseRoot = invalid then
        set.poseRoot = createObject("roSGNode", "Group")
        set.group.insertChild(set.poseRoot, 0)
        set.poseRoot.id = set.tail.id + "_bend"
        set.poseTracks = []
        set.posePosters = []
        set.poseAnim = m.top.createChild("Animation")
        set.poseAnim.repeat = true
        set.poseAnim.easeFunction = "linear"
        set.posePlaying = false
        ' Store both upright directions as pixels. Never reflect the SceneGraph
        ' transform: the combination with the parent turn can invert the body.
        set.poseName = m.top.species
        prefix = "pkg:/images/fish/" + set.poseName + "_morph_"
        suffix = ""
        rearX = 0.0
        frontX = morph.split
        if set.name = "mirrored" then
            suffix = "_right"
            rearX = morph.width - morph.rear
            frontX = 0.0
        end if
        for i = 0 to morph.count - 1
            pose = set.poseRoot.createChild("Poster")
            pose.id = set.tail.id + "_pose_" + i.toStr()
            pose.width = morph.rear
            pose.height = morph.height
            pose.opacity = 0.0
            pose.translation = [rearX, 0.0]
            pose.uri = prefix + i.toStr() + suffix + ".webp"
            interp = set.poseAnim.createChild("FloatFieldInterpolator")
            interp.fieldToInterp = [pose.id + ".opacity"]
            set.poseTracks.push(interp)
            set.posePosters.push(pose)
        end for
        front = set.poseRoot.createChild("Poster")
        front.width = morph.width - morph.split
        front.height = morph.height
        front.translation = [frontX, 0.0]
        front.uri = prefix + "front" + suffix + ".webp"
    end if
    x = morph.x
    if set.name = "mirrored" then x = morph.mirroredX
    set.poseRoot.translation = [x, morph.y]
    set.body.visible = false
    set.body.uri = ""
    set.tail.visible = false
    set.tail.uri = ""
end sub

function fishMorphSpecies() as object
    return {
        emperor_angelfish: { count: 25, width: 280, height: 190, split: 85, rear: 89, x: -47, mirroredX: -47.0, y: -18 }
        flashlight_fish: { count: 11, width: 96, height: 94, split: 44, rear: 48, x: -19, mirroredX: -19.0, y: -15 }
        green_chromis: { count: 11, width: 80, height: 71, split: 38, rear: 42, x: -17, mirroredX: -17.0, y: -15 }
        lionfish: { count: 25, width: 280, height: 253, split: 111, rear: 115, x: -60, mirroredX: -60.0, y: -22 }
        mandarin_dragonet: { count: 13, width: 110, height: 78, split: 50, rear: 54, x: -24, mirroredX: -24.0, y: -15 }
        moorish_idol: { count: 25, width: 230, height: 206, split: 83, rear: 87, x: 0, mirroredX: 0.0, y: -19 }
        ocellaris_clownfish: { count: 15, width: 130, height: 97, split: 60, rear: 64, x: -29, mirroredX: -29.0, y: -15 }
        royal_gramma: { count: 13, width: 110, height: 80, split: 49, rear: 53, x: -22, mirroredX: -22.0, y: -15 }
        yellow_tang: { count: 23, width: 200, height: 172, split: 80, rear: 84, x: -40, mirroredX: -40.0, y: -17 }
        royal_blue_tang: { count: 33, width: 240, height: 129, split: 124, rear: 128, x: -45, mirroredX: -45, y: -8 }
    }
end function

' Poster size is set explicitly from the rig (Posters draw at natural size otherwise).
' Tail and fin pivots become scaleRotateCenter, in each layer's own pixels.
sub fishSetLayer(poster as object, layer as object)
    poster.uri = layer.uri
    poster.width = layer.width
    poster.height = layer.height
    poster.translation = layer.offset
    if layer.pivot <> invalid then poster.scaleRotateCenter = layer.pivot
end sub

' One swim cycle: a sampled sine with the tail extremes at fractions 0.25 and 0.75; the tail's
' foreshortening (tailSway) peaks at those same extremes, twice per cycle.
' Fin keys retain their original quarter-cycle offset on the independent fin clock.
' Rotation is in radians. The mirrored set's
' swing_deg is negated in the rig, so both sets beat the same way on screen.
sub fishBuildSwimKeys(set as object, tailDeg as float, finDeg as float)
    keep = m.tailRotKeep
    if m.top.species = "royal_blue_tang" then keep = 0.6
    set.tailAmplitude = tailDeg * keep * 3.14159265 / 180.0
    if set.poseTracks = invalid then fishApplyTailCurve(set, 0.0, false)
    keys = []
    for i = 0 to 8
        keys.push(i / 8.0)
    end for
    set.finInterp.key = keys
    set.finInterp.keyValue = fishFinValues(finDeg)
end sub

sub fishApplyTailCurve(set as object, phase as float, slowTail as boolean)
    if set.poseTracks <> invalid then
        fishTailPoseKeys(set, phase, slowTail)
        return
    end if
    depth = m.tailDepth
    curve = fishBeatTailCurve(phase, set.tailAmplitude, depth)
    set.tailInterp.key = curve.keys
    set.tailInterp.keyValue = curve.rotations
    set.tailSway.key = curve.keys
    set.tailSway.keyValue = curve.scales
end sub

' Adjacent poses blend for the whole interval, not only at a discrete
' switch. Opacity tracks are sparse and run natively. The boosted midpoint
' keeps the opaque interior from noticeably dimming during the transition.
sub fishTailPoseKeys(set as object, phase as float, slowTail as boolean)
    slowTail = false
    if m.wholePoseCurves = invalid then m.wholePoseCurves = fishWholePoseCurves()
    curves = m.wholePoseCurves
    if slowTail then
        if m.slowWholePoseCurves = invalid then m.slowWholePoseCurves = fishSlowWholePoseCurves()
        curves = m.slowWholePoseCurves
    end if
    count = set.poseTracks.count()
    if count <> 33 then
        if m.morphCurves = invalid then m.morphCurves = {}
        cacheKey = count.toStr()
        if slowTail then cacheKey = cacheKey + "_slow"
        if m.morphCurves[cacheKey] = invalid then m.morphCurves[cacheKey] = fishSampledCurves(count)
        curves = m.morphCurves[cacheKey]
    end if
    for n = 0 to count - 1
        curve = curves[n]
        ticks = curve.ticks
        weights = curve.weights
        plan = fishRotatePoseTrack(ticks, weights, phase)
        set.posePosters[n].opacity = plan.values[0]
        fishSetKeys(set.poseTracks[n], plan.keys, plan.values)
    end for
end sub

' Find the phase once. Copy the two sorted slices in playback order instead
' of scanning the same keyframe list three times on every speed change/turn.
function fishRotatePoseTrack(ticks as object, weights as object, phase as float) as object
    last = ticks.count() - 1
    lo = 0
    hi = last
    while hi - lo > 1
        mid = Int((lo + hi) / 2)
        if ticks[mid] <= phase then
            lo = mid
        else
            hi = mid
        end if
    end while
    fraction = (phase - ticks[lo]) / (ticks[hi] - ticks[lo])
    atStart = weights[lo] + fraction * (weights[hi] - weights[lo])
    keys = [0.0]
    values = [atStart]
    for i = hi to last - 1
        keys.push(ticks[i] - phase)
        values.push(weights[i])
    end for
    for i = 0 to lo
        if ticks[i] >= phase then exit for
        rel = ticks[i] - phase + 1
        if rel < 1.0 then
            keys.push(rel)
            values.push(weights[i])
        end if
    end for
    keys.push(1.0)
    values.push(atStart)
    return { keys: keys, values: values }
end function

function fishWholePoseCurves() as object
    return [
        { ticks: [0, 0.929834669, 0.931794597, 0.95, 0.968205403, 0.970165331, 1], weights: [0, 0, 0.9999999, 1, 0.9999999, 0, 0] }
        { ticks: [0, 0.910842792, 0.912695356, 0.929834669, 0.932286433, 0.934756911, 0.937246572, 0.939755896, 0.94228538, 0.944835536, 0.947406894, 0.95, 0.952593106, 0.955164464, 0.95771462, 0.960244104, 0.962753428, 0.965243089, 0.967713567, 0.970165331, 0.987304644, 0.989157208, 1], weights: [0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0] }
        { ticks: [0, 0.005416011, 0.007179496, 0.892820504, 0.894583989, 0.910842792, 0.913160027, 0.915492715, 0.917841223, 0.920205927, 0.922587217, 0.924985494, 0.927401169, 0.929834669, 0.970165331, 0.972598831, 0.975014506, 0.977412783, 0.979794073, 0.982158777, 0.984507285, 0.986839973, 0.989157208, 1], weights: [1, 1, 0.0000002, 0.0000002, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1] }
        { ticks: [0, 0.000523711, 0.002755367, 0.004973865, 0.007179496, 0.022705011, 0.024394046, 0.875605954, 0.877294989, 0.892820504, 0.895026135, 0.897244633, 0.899476289, 0.901721406, 0.903980293, 0.906253266, 0.908540654, 0.910842792, 0.989157208, 0.991459346, 0.993746734, 0.996019707, 0.998278594, 1], weights: [0.5958417, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0, 0.125, 0.25, 0.375, 0.5, 0.5958417] }
        { ticks: [0, 0.007179496, 0.009372546, 0.011553292, 0.013722005, 0.015878947, 0.018024375, 0.020158539, 0.022281684, 0.024394046, 0.039304982, 0.040931461, 0.859068539, 0.860695018, 0.875605954, 0.877718316, 0.879841461, 0.881975625, 0.884121053, 0.886277995, 0.888446708, 0.890627454, 0.892820504, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000001, 0.0000001, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.024394046, 0.026495857, 0.028587345, 0.030668729, 0.032740224, 0.034802042, 0.036854388, 0.038897462, 0.040931461, 0.055325113, 0.056898866, 0.843101134, 0.844674887, 0.859068539, 0.861102538, 0.863145612, 0.865197958, 0.867259776, 0.869331271, 0.871412655, 0.873504143, 0.875605954, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999998, 0.0000003, 0.0000003, 0.9999998, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.040931461, 0.042956576, 0.044972995, 0.0469809, 0.048980471, 0.050971884, 0.052955309, 0.054930915, 0.056898866, 0.070856265, 0.072385547, 0.827614453, 0.829143735, 0.843101134, 0.845069085, 0.847044691, 0.849028116, 0.851019529, 0.8530191, 0.855027005, 0.857043424, 0.859068539, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.056898866, 0.058859324, 0.060812445, 0.062758384, 0.064697292, 0.066629319, 0.068554609, 0.070473305, 0.072385547, 0.085975252, 0.087467101, 0.812532899, 0.814024748, 0.827614453, 0.829526695, 0.831445391, 0.833370681, 0.835302708, 0.837241616, 0.839187555, 0.841140676, 0.843101134, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000003, 0.0000003, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.072385547, 0.074291472, 0.076191216, 0.07808491, 0.079972684, 0.081854666, 0.083730981, 0.085601753, 0.087467101, 0.100748031, 0.102208545, 0.797791455, 0.799251969, 0.812532899, 0.814398247, 0.816269019, 0.818145334, 0.820027316, 0.82191509, 0.823808784, 0.825708528, 0.827614453, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.087467101, 0.089327146, 0.091182004, 0.093031791, 0.094876618, 0.096716599, 0.098551842, 0.100382455, 0.102208545, 0.115232125, 0.116666667, 0.783333333, 0.784767875, 0.797791455, 0.799617545, 0.801448158, 0.803283401, 0.805123382, 0.806968209, 0.808817996, 0.810672854, 0.812532899, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999998, 0, 0, 0.9999998, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.102208545, 0.104030216, 0.105847571, 0.107660713, 0.10946974, 0.111274753, 0.113075847, 0.11487312, 0.116666667, 0.12947849, 0.130891855, 0.769108145, 0.77052151, 0.783333333, 0.78512688, 0.786924153, 0.788725247, 0.79053026, 0.792339287, 0.794152429, 0.795969784, 0.797791455, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000001, 0.0000001, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.116666667, 0.11845658, 0.120242952, 0.122025874, 0.123805437, 0.125581729, 0.127354838, 0.129124852, 0.130891855, 0.143532995, 0.144929537, 0.755070463, 0.756467005, 0.769108145, 0.770875148, 0.772645162, 0.774418271, 0.776194563, 0.777974126, 0.779757048, 0.78154342, 0.783333333, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.130891855, 0.132655934, 0.134417171, 0.136175651, 0.137931456, 0.139684666, 0.141435364, 0.143183627, 0.144929537, 0.1574376, 0.15882134, 0.74117866, 0.7425624, 0.755070463, 0.756816373, 0.758564636, 0.760315334, 0.762068544, 0.763824349, 0.765582829, 0.767344066, 0.769108145, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.144929537, 0.146673171, 0.148414607, 0.150153922, 0.151891193, 0.153626495, 0.155359904, 0.157091494, 0.15882134, 0.17123134, 0.172606053, 0.727393947, 0.72876866, 0.74117866, 0.742908506, 0.744640096, 0.746373505, 0.748108807, 0.749846078, 0.751585393, 0.753326829, 0.755070463, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.15882134, 0.160549515, 0.162276093, 0.164001146, 0.165724746, 0.167446966, 0.169167876, 0.170887548, 0.172606053, 0.184951154, 0.186320448, 0.713679552, 0.715048846, 0.727393947, 0.729112452, 0.730832124, 0.732553034, 0.734275254, 0.735998854, 0.737723907, 0.739450485, 0.74117866, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.172606053, 0.174323461, 0.176039841, 0.177755265, 0.1794698, 0.181183518, 0.182896485, 0.184608773, 0.186320448, 0.198632618, 0.2, 0.7, 0.701367382, 0.713679552, 0.715391227, 0.717103515, 0.718816482, 0.7205302, 0.722244735, 0.723960159, 0.725676539, 0.727393947, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999997, 0, 0, 0.9999997, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.186320448, 0.188031579, 0.189742235, 0.191452484, 0.193162394, 0.194872033, 0.196581468, 0.198290768, 0.2, 0.212310607, 0.213679552, 0.686320448, 0.687689393, 0.7, 0.701709232, 0.703418532, 0.705127967, 0.706837606, 0.708547516, 0.710257765, 0.711968421, 0.713679552, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0.0000002, 0.0000002, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.2, 0.201709232, 0.203418532, 0.205127967, 0.206837606, 0.208547516, 0.210257765, 0.211968421, 0.213679552, 0.226019937, 0.227393947, 0.672606053, 0.673980063, 0.686320448, 0.688031579, 0.689742235, 0.691452484, 0.693162394, 0.694872033, 0.696581468, 0.698290768, 0.7, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999997, 0.0000001, 0.0000001, 0.9999997, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.213679552, 0.215391227, 0.217103515, 0.218816482, 0.2205302, 0.222244735, 0.223960159, 0.225676539, 0.227393947, 0.23979599, 0.24117866, 0.65882134, 0.66020401, 0.672606053, 0.674323461, 0.676039841, 0.677755265, 0.6794698, 0.681183518, 0.682896485, 0.684608773, 0.686320448, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0.0000002, 0.0000002, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.227393947, 0.229112452, 0.230832124, 0.232553034, 0.234275254, 0.235998854, 0.237723907, 0.239450485, 0.24117866, 0.253675377, 0.255070463, 0.644929537, 0.646324623, 0.65882134, 0.660549515, 0.662276093, 0.664001146, 0.665724746, 0.667446966, 0.669167876, 0.670887548, 0.672606053, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.24117866, 0.242908506, 0.244640096, 0.246373505, 0.248108807, 0.249846078, 0.251585393, 0.253326829, 0.255070463, 0.267696652, 0.269108145, 0.630891855, 0.632303348, 0.644929537, 0.646673171, 0.648414607, 0.650153922, 0.651891193, 0.653626495, 0.655359904, 0.657091494, 0.65882134, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.255070463, 0.256816373, 0.258564636, 0.260315334, 0.262068544, 0.263824349, 0.265582829, 0.267344066, 0.269108145, 0.281901117, 0.283333333, 0.616666667, 0.618098883, 0.630891855, 0.632655934, 0.634417171, 0.636175651, 0.637931456, 0.639684666, 0.641435364, 0.643183627, 0.644929537, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999998, 0.0000002, 0.0000002, 0.9999998, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.269108145, 0.270875148, 0.272645162, 0.274418271, 0.276194563, 0.277974126, 0.279757048, 0.28154342, 0.283333333, 0.29633377, 0.297791455, 0.602208545, 0.60366623, 0.616666667, 0.61845658, 0.620242952, 0.622025874, 0.623805437, 0.625581729, 0.627354838, 0.629124852, 0.630891855, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0.0000001, 0.0000001, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.283333333, 0.28512688, 0.286924153, 0.288725247, 0.29053026, 0.292339287, 0.294152429, 0.295969784, 0.297791455, 0.311044444, 0.312532899, 0.587467101, 0.588955556, 0.602208545, 0.604030216, 0.605847571, 0.607660713, 0.60946974, 0.611274753, 0.613075847, 0.61487312, 0.616666667, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.297791455, 0.299617545, 0.301448158, 0.303283401, 0.305123382, 0.306968209, 0.308817996, 0.310672854, 0.312532899, 0.326089214, 0.327614453, 0.572385547, 0.573910786, 0.587467101, 0.589327146, 0.591182004, 0.593031791, 0.594876618, 0.596716599, 0.598551842, 0.600382455, 0.602208545, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.312532899, 0.314398247, 0.316269019, 0.318145334, 0.320027316, 0.32191509, 0.323808784, 0.325708528, 0.327614453, 0.341532176, 0.343101134, 0.556898866, 0.558467824, 0.572385547, 0.574291472, 0.576191216, 0.57808491, 0.579972684, 0.581854666, 0.583730981, 0.585601753, 0.587467101, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.327614453, 0.329526695, 0.331445391, 0.333370681, 0.335302708, 0.337241616, 0.339187555, 0.341140676, 0.343101134, 0.357447745, 0.359068539, 0.540931461, 0.542552255, 0.556898866, 0.558859324, 0.560812445, 0.562758384, 0.564697292, 0.566629319, 0.568554609, 0.570473305, 0.572385547, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.343101134, 0.345069085, 0.347044691, 0.349028116, 0.351019529, 0.3530191, 0.355027005, 0.357043424, 0.359068539, 0.373923672, 0.375605954, 0.524394046, 0.526076328, 0.540931461, 0.542956576, 0.544972995, 0.5469809, 0.548980471, 0.550971884, 0.552955309, 0.554930915, 0.556898866, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999998, 0.0000001, 0.0000001, 0.9999998, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.359068539, 0.361102538, 0.363145612, 0.365197958, 0.367259776, 0.369331271, 0.371412655, 0.373504143, 0.375605954, 0.391065071, 0.392820504, 0.507179496, 0.508934929, 0.524394046, 0.526495857, 0.528587345, 0.530668729, 0.532740224, 0.534802042, 0.536854388, 0.538897462, 0.540931461, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999998, 0, 0, 0.9999998, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.375605954, 0.377718316, 0.379841461, 0.381975625, 0.384121053, 0.386277995, 0.388446708, 0.390627454, 0.392820504, 0.408999891, 0.410842792, 0.489157208, 0.491000109, 0.507179496, 0.509372546, 0.511553292, 0.513722005, 0.515878947, 0.518024375, 0.520158539, 0.522281684, 0.524394046, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999998, 0.0000002, 0.0000002, 0.9999998, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.392820504, 0.395026135, 0.397244633, 0.399476289, 0.401721406, 0.403980293, 0.406253266, 0.408540654, 0.410842792, 0.427886429, 0.429834669, 0.470165331, 0.472113571, 0.489157208, 0.491459346, 0.493746734, 0.496019707, 0.498278594, 0.500523711, 0.502755367, 0.504973865, 0.507179496, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000001, 0.0000001, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.410842792, 0.413160027, 0.415492715, 0.417841223, 0.420205927, 0.422587217, 0.424985494, 0.427401169, 0.429834669, 0.447923758, 0.45, 0.452076242, 0.470165331, 0.472598831, 0.475014506, 0.477412783, 0.479794073, 0.482158777, 0.484507285, 0.486839973, 0.489157208, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999998, 0, 0.9999998, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        { ticks: [0, 0.429834669, 0.432286433, 0.434756911, 0.437246572, 0.439755896, 0.44228538, 0.444835536, 0.447406894, 0.45, 0.452593106, 0.455164464, 0.45771462, 0.460244104, 0.462753428, 0.465243089, 0.467713567, 0.470165331, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
    ]
end function

function fishSlowWholePoseCurves() as object
    curves = fishWholePoseCurves()
    curves[0] = { ticks: [0, 0.929834669, 0.930242016, 0.930649872, 0.969350128, 0.969757984, 0.970165331, 1], weights: [0, 0, 0.5312319, 1, 1, 0.5312319, 0, 0] }
    curves[1] = { ticks: [0, 0.910842792, 0.91122794, 0.911613509, 0.912772758, 0.913547726, 0.914713413, 0.915492715, 0.916664968, 0.917841223, 0.919021526, 0.920205927, 0.922189167, 0.924584584, 0.929834669, 0.932286433, 0.934343845, 0.936414524, 0.938498745, 0.940176063, 0.941862378, 0.943557841, 0.944835536, 0.946118531, 0.946976839, 0.947837553, 0.948700694, 0.94913318, 0.949566282, 0.95, 0.950433718, 0.95086682, 0.951299306, 0.952162447, 0.953023161, 0.953881469, 0.954737391, 0.956016845, 0.957291044, 0.958981914, 0.960663711, 0.962336586, 0.964000686, 0.968123482, 0.970165331, 0.975014506, 0.977014261, 0.979002172, 0.979794073, 0.980978474, 0.981765795, 0.98255131, 0.983335032, 0.984116975, 0.984897155, 0.985675583, 0.986452274, 0.987227242, 0.988386491, 0.98877206, 0.989157208, 1], weights: [0, 0, 0.2905918, 0.5635898, 0.6512429, 0.7043621, 0.7758808, 0.8180664, 0.8704688, 0.9138874, 0.9485885, 0.975, 0.9869934, 0.9956488, 1, 0.875, 0.7708333, 0.6666667, 0.5625, 0.4791667, 0.3958333, 0.3125, 0.25, 0.1875, 0.1458333, 0.1041667, 0.0625, 0.0416667, 0.0208333, 0, 0.0208333, 0.0416667, 0.0625, 0.1041667, 0.1458333, 0.1875, 0.2291667, 0.2916667, 0.3541667, 0.4375, 0.5208333, 0.6041667, 0.6875, 0.8958333, 1, 0.9965625, 0.9905261, 0.9803601, 0.975, 0.9485885, 0.9264053, 0.9003995, 0.8704688, 0.8365421, 0.7975241, 0.7531373, 0.7043621, 0.6512429, 0.5635898, 0.2905918, 0, 0] }
    curves[2] = { ticks: [0, 0.000150467, 0.002384346, 0.002755367, 0.005710491, 0.007179496, 0.892820504, 0.894289509, 0.897244633, 0.897615654, 0.899849533, 0.90097152, 0.901721406, 0.903980293, 0.906253266, 0.908540654, 0.910842792, 0.913160027, 0.915883025, 0.917841223, 0.920205927, 0.922189167, 0.923384735, 0.924584584, 0.92699733, 0.929834669, 0.970165331, 0.97300267, 0.975415416, 0.976615265, 0.977810833, 0.979794073, 0.982158777, 0.984116975, 0.986839973, 0.989157208, 0.991459346, 0.993746734, 0.996019707, 0.998278594, 0.99902848, 1], weights: [0.7126489, 0.6990704, 0.4859893, 0.449707, 0.144185, 0, 0, 0.144185, 0.449707, 0.4859893, 0.6990704, 0.8003212, 0.865, 0.90746, 0.9453125, 0.9759451, 1, 0.9098273, 0.7848209, 0.6843121, 0.553125, 0.423947, 0.3506721, 0.2803514, 0.1474658, 0, 0, 0.1474658, 0.2803514, 0.3506721, 0.423947, 0.553125, 0.6843121, 0.7848209, 0.9098273, 1, 0.9759451, 0.9453125, 0.90746, 0.865, 0.8003212, 0.7126489] }
    curves[3] = { ticks: [0, 0.000150467, 0.002012959, 0.00423581, 0.007179496, 0.015878947, 0.020158539, 0.024394046, 0.875605954, 0.879841461, 0.884121053, 0.892820504, 0.89576419, 0.897987041, 0.899849533, 0.901721406, 0.903980293, 0.906253266, 0.907395137, 0.908540654, 0.909689858, 0.910842792, 0.989157208, 0.990310142, 0.991459346, 0.992604863, 0.993746734, 0.996019707, 0.998278594, 1], weights: [0.8414833, 0.8462566, 0.8954663, 0.944781, 1, 0.84, 0.425, 0, 0, 0.425, 0.84, 1, 0.944781, 0.8954663, 0.8462566, 0.786875, 0.5747071, 0.3696289, 0.2727371, 0.1786337, 0.0876328, 0, 0, 0.0876328, 0.1786337, 0.2727371, 0.3696289, 0.5747071, 0.786875, 0.8414833] }
    curves[29] = { ticks: [0, 0.375605954, 0.379841461, 0.384121053, 0.392820504, 0.397615654, 0.399849533, 0.401721406, 0.402849109, 0.403980293, 0.405114998, 0.406253266, 0.407395137, 0.408158407, 0.409306378, 0.410073753, 0.410458064, 0.410842792, 0.489157208, 0.489541936, 0.489926247, 0.490693622, 0.491841593, 0.492604863, 0.493746734, 0.494885002, 0.496019707, 0.497150891, 0.498278594, 0.500150467, 0.502384346, 0.507179496, 0.515878947, 0.520158539, 0.524394046, 1], weights: [0, 0, 0.425, 0.84, 1, 0.9177941, 0.8866347, 0.865, 0.7886045, 0.7196656, 0.6589098, 0.6069336, 0.5660682, 0.5439925, 0.5187786, 0.5072721, 0.2760479, 0, 0, 0.2760479, 0.5072721, 0.5187786, 0.5439925, 0.5660682, 0.6069336, 0.6589098, 0.7196656, 0.7886045, 0.865, 0.8866347, 0.9177941, 1, 0.84, 0.425, 0, 0] }
    curves[30] = { ticks: [0, 0.392820504, 0.395394983, 0.397244633, 0.399476289, 0.401721406, 0.404358134, 0.406633487, 0.40892331, 0.410842792, 0.412772758, 0.415102845, 0.41744869, 0.420205927, 0.422189167, 0.424184155, 0.427401169, 0.429021495, 0.42942783, 0.429834669, 0.470165331, 0.47057217, 0.470978505, 0.472598831, 0.475815845, 0.477810833, 0.479794073, 0.48255131, 0.484897155, 0.487227242, 0.489157208, 0.49107669, 0.493366513, 0.495641866, 0.498278594, 0.500523711, 0.502755367, 0.504605017, 0.507179496, 1], weights: [0, 0, 0.2443659, 0.4174805, 0.6066937, 0.786875, 0.8271897, 0.874956, 0.9364551, 1, 0.9861834, 0.975782, 0.9723516, 0.975, 0.9664839, 0.9710135, 0.99122, 0.9988112, 0.5310723, 0, 0, 0.5310723, 0.9988112, 0.99122, 0.9710135, 0.9664839, 0.975, 0.9723516, 0.975782, 0.9861834, 1, 0.9364551, 0.874956, 0.8271897, 0.786875, 0.6066937, 0.4174805, 0.2443659, 0, 0] }
    curves[31] = { ticks: [0, 0.410842792, 0.411999501, 0.413160027, 0.415102845, 0.416664968, 0.418627639, 0.420205927, 0.421791586, 0.423784206, 0.429834669, 0.44913318, 0.449566282, 0.45, 0.450433718, 0.45086682, 0.470165331, 0.476215794, 0.478208414, 0.479794073, 0.481372361, 0.483335032, 0.484897155, 0.486839973, 0.488000499, 0.489157208, 1], weights: [0, 0, 0.081216, 0.1592375, 0.2819398, 0.3708312, 0.474558, 0.553125, 0.6150164, 0.7013989, 1, 1, 0.5312319, 0, 0.5312319, 1, 1, 0.7013989, 0.6150164, 0.553125, 0.474558, 0.3708312, 0.2819398, 0.1592375, 0.081216, 0, 0] }
    curves[32] = { ticks: [0, 0.429834669, 0.432286433, 0.434343845, 0.436414524, 0.438498745, 0.440176063, 0.441862378, 0.443557841, 0.444835536, 0.446118531, 0.446976839, 0.447837553, 0.448700694, 0.44913318, 0.449566282, 0.45, 0.450433718, 0.45086682, 0.451299306, 0.452162447, 0.453023161, 0.453881469, 0.455164464, 0.456442159, 0.458137622, 0.459823937, 0.461501255, 0.463585476, 0.465656155, 0.467713567, 0.470165331, 1], weights: [0, 0, 0.125, 0.2291667, 0.3333333, 0.4375, 0.5208333, 0.6041667, 0.6875, 0.75, 0.8125, 0.8541667, 0.8958333, 0.9375, 0.9583333, 0.9791667, 1, 0.9791667, 0.9583333, 0.9375, 0.8958333, 0.8541667, 0.8125, 0.75, 0.6875, 0.6041667, 0.5208333, 0.4375, 0.3333333, 0.2291667, 0.125, 0, 0] }
    return curves
end function


function fishSampledCurves(count as integer) as object
    if count = 11 then
        return [
            { ticks: [0, 0.005062335, 0.010682453, 0.889317547, 0.894937665, 0.95, 1], weights: [1, 1, 0, 0, 1, 1, 1] }
            { ticks: [0, 0.003644329, 0.010682453, 0.058154412, 0.063146723, 0.836853277, 0.841845588, 0.889317547, 0.896355671, 0.903527399, 0.910842792, 0.918312855, 0.925949652, 0.933766444, 0.941777846, 0.95, 0.958222154, 0.966233556, 0.974050348, 0.981687145, 0.989157208, 0.996472601, 1], weights: [0.811481, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.811481] }
            { ticks: [0, 0.010682453, 0.017596198, 0.024394046, 0.031083812, 0.037672719, 0.044167459, 0.050574246, 0.056898866, 0.063146723, 0.106283106, 0.110914067, 0.789085933, 0.793716894, 0.836853277, 0.843101134, 0.849425754, 0.855832541, 0.862327281, 0.868916188, 0.875605954, 0.882403802, 0.889317547, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.063146723, 0.069322871, 0.075432052, 0.081478727, 0.087467101, 0.093401149, 0.099284637, 0.10512114, 0.110914067, 0.151613364, 0.156052754, 0.743947246, 0.748386636, 0.789085933, 0.79487886, 0.800715363, 0.806598851, 0.812532899, 0.818521273, 0.824567948, 0.830677129, 0.836853277, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.110914067, 0.116666667, 0.122382053, 0.12806321, 0.133713012, 0.139334228, 0.144929537, 0.150501537, 0.156052754, 0.195624205, 0.2, 0.7, 0.704375795, 0.743947246, 0.749498463, 0.755070463, 0.760665772, 0.766286988, 0.77193679, 0.777617947, 0.783333333, 0.789085933, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.156052754, 0.161585649, 0.167102629, 0.172606053, 0.178098241, 0.183581478, 0.189058026, 0.194530124, 0.2, 0.239519581, 0.243947246, 0.656052754, 0.660480419, 0.7, 0.705469876, 0.710941974, 0.716418522, 0.721901759, 0.727393947, 0.732897371, 0.738414351, 0.743947246, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000001, 0.0000001, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.2, 0.205469876, 0.210941974, 0.216418522, 0.221901759, 0.227393947, 0.232897371, 0.238414351, 0.243947246, 0.284480779, 0.289085933, 0.610914067, 0.615519221, 0.656052754, 0.661585649, 0.667102629, 0.672606053, 0.678098241, 0.683581478, 0.689058026, 0.694530124, 0.7, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0.0000001, 0.0000001, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.243947246, 0.249498463, 0.255070463, 0.260665772, 0.266286988, 0.27193679, 0.277617947, 0.283333333, 0.289085933, 0.331906854, 0.336853277, 0.563146723, 0.568093146, 0.610914067, 0.616666667, 0.622382053, 0.62806321, 0.633713012, 0.639334228, 0.644929537, 0.650501537, 0.656052754, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.289085933, 0.29487886, 0.300715363, 0.306598851, 0.312532899, 0.318521273, 0.324567948, 0.330677129, 0.336853277, 0.383777018, 0.389317547, 0.510682453, 0.516222982, 0.563146723, 0.569322871, 0.575432052, 0.581478727, 0.587467101, 0.593401149, 0.599284637, 0.60512114, 0.610914067, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.336853277, 0.343101134, 0.349425754, 0.355832541, 0.362327281, 0.368916188, 0.375605954, 0.382403802, 0.389317547, 0.443404871, 0.45, 0.456595129, 0.510682453, 0.517596198, 0.524394046, 0.531083812, 0.537672719, 0.544167459, 0.550574246, 0.556898866, 0.563146723, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.389317547, 0.396355671, 0.403527399, 0.410842792, 0.418312855, 0.425949652, 0.433766444, 0.441777846, 0.45, 0.458222154, 0.466233556, 0.474050348, 0.481687145, 0.489157208, 0.496472601, 0.503644329, 0.510682453, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        ]
    end if
    if count = 13 then
        return [
            { ticks: [0, 0.001269077, 0.898730923, 0.903527399, 0.95, 0.996472601, 1], weights: [0.2645853, 0, 0, 1, 1, 1, 0.2645853] }
            { ticks: [0, 0.001269077, 0.042012616, 0.046312533, 0.853687467, 0.857987384, 0.898730923, 0.904736369, 0.910842792, 0.917056606, 0.923384735, 0.929834669, 0.936414524, 0.943133109, 0.95, 0.956866891, 0.963585476, 0.970165331, 0.976615265, 0.982943394, 0.989157208, 0.995263631, 1], weights: [0.9735849, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 0.9735849] }
            { ticks: [0, 0.001269077, 0.007179496, 0.013000421, 0.018737002, 0.024394046, 0.029976043, 0.0354872, 0.040931461, 0.046312533, 0.083481129, 0.087467101, 0.812532899, 0.816518871, 0.853687467, 0.859068539, 0.8645128, 0.870023957, 0.875605954, 0.881262998, 0.886999579, 0.892820504, 0.898730923, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000001, 0.0000001, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.046312533, 0.051633905, 0.056898866, 0.062110526, 0.067271824, 0.072385547, 0.077454343, 0.082480728, 0.087467101, 0.122382053, 0.126173115, 0.773826885, 0.777617947, 0.812532899, 0.817519272, 0.822545657, 0.827614453, 0.832728176, 0.837889474, 0.843101134, 0.848366095, 0.853687467, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.087467101, 0.092415752, 0.097328868, 0.102208545, 0.107056794, 0.111875548, 0.116666667, 0.121431944, 0.126173115, 0.159743236, 0.163426293, 0.736573707, 0.740256764, 0.773826885, 0.778568056, 0.783333333, 0.788124452, 0.792943206, 0.797791455, 0.802671132, 0.807584248, 0.812532899, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.126173115, 0.130891855, 0.135589793, 0.140268507, 0.144929537, 0.149574381, 0.154204504, 0.15882134, 0.163426293, 0.196353553, 0.2, 0.7, 0.703646447, 0.736573707, 0.74117866, 0.745795496, 0.750425619, 0.755070463, 0.759731493, 0.764410207, 0.769108145, 0.773826885, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.163426293, 0.168020744, 0.172606053, 0.177183559, 0.181754587, 0.186320448, 0.190882442, 0.195441864, 0.2, 0.232897371, 0.236573707, 0.663426293, 0.667102629, 0.7, 0.704558136, 0.709117558, 0.713679552, 0.718245413, 0.722816441, 0.727393947, 0.731979256, 0.736573707, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.2, 0.204558136, 0.209117558, 0.213679552, 0.218245413, 0.222816441, 0.227393947, 0.231979256, 0.236573707, 0.270050177, 0.273826885, 0.626173115, 0.629949823, 0.663426293, 0.668020744, 0.672606053, 0.677183559, 0.681754587, 0.686320448, 0.690882442, 0.695441864, 0.7, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000001, 0.0000001, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.236573707, 0.24117866, 0.245795496, 0.250425619, 0.255070463, 0.259731493, 0.264410207, 0.269108145, 0.273826885, 0.308571067, 0.312532899, 0.587467101, 0.591428933, 0.626173115, 0.630891855, 0.635589793, 0.640268507, 0.644929537, 0.649574381, 0.654204504, 0.65882134, 0.663426293, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.273826885, 0.278568056, 0.283333333, 0.288124452, 0.292943206, 0.297791455, 0.302671132, 0.307584248, 0.312532899, 0.349425754, 0.353687467, 0.546312533, 0.550574246, 0.587467101, 0.592415752, 0.597328868, 0.602208545, 0.607056794, 0.611875548, 0.616666667, 0.621431944, 0.626173115, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.312532899, 0.317519272, 0.322545657, 0.327614453, 0.332728176, 0.337889474, 0.343101134, 0.348366095, 0.353687467, 0.393995257, 0.398730923, 0.501269077, 0.506004743, 0.546312533, 0.551633905, 0.556898866, 0.562110526, 0.567271824, 0.572385547, 0.577454343, 0.582480728, 0.587467101, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0.0000001, 0.0000001, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.353687467, 0.359068539, 0.3645128, 0.370023957, 0.375605954, 0.381262998, 0.386999579, 0.392820504, 0.398730923, 0.444494302, 0.45, 0.455505698, 0.501269077, 0.507179496, 0.513000421, 0.518737002, 0.524394046, 0.529976043, 0.5354872, 0.540931461, 0.546312533, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.398730923, 0.404736369, 0.410842792, 0.417056606, 0.423384735, 0.429834669, 0.436414524, 0.443133109, 0.45, 0.456866891, 0.463585476, 0.470165331, 0.476615265, 0.482943394, 0.489157208, 0.495263631, 0.501269077, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        ]
    end if
    if count = 15 then
        return [
            { ticks: [0, 0.905602389, 0.909788534, 0.95, 0.990211466, 0.994397611, 1], weights: [0.0000001, 0.0000001, 1, 1, 1, 0.0000001, 0.0000001] }
            { ticks: [0, 0.030134469, 0.033919578, 0.866080422, 0.869865531, 0.905602389, 0.910842792, 0.916162087, 0.921564608, 0.927054991, 0.932638201, 0.93831956, 0.94410478, 0.95, 0.95589522, 0.96168044, 0.967361799, 0.972945009, 0.978435392, 0.983837913, 0.989157208, 0.994397611, 1], weights: [1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1] }
            { ticks: [0, 0.004657731, 0.009684828, 0.014647834, 0.019549913, 0.024394046, 0.029183047, 0.033919578, 0.06668442, 0.070199604, 0.829800396, 0.83331558, 0.866080422, 0.870816953, 0.875605954, 0.880450087, 0.885352166, 0.890315172, 0.895342269, 0.900436816, 0.905602389, 0.994397611, 0.999563184, 1], weights: [0.1357177, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0, 0.125, 0.1357177] }
            { ticks: [0, 0.033919578, 0.038606155, 0.043245164, 0.047838869, 0.052389421, 0.056898866, 0.061369153, 0.065802141, 0.070199604, 0.100956851, 0.1042901, 0.7957099, 0.799043149, 0.829800396, 0.834197859, 0.838630847, 0.843101134, 0.847610579, 0.852161131, 0.856754836, 0.861393845, 0.866080422, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.070199604, 0.07456324, 0.078894673, 0.083195462, 0.087467101, 0.091711027, 0.095928622, 0.100121218, 0.1042901, 0.133713012, 0.136928462, 0.763071538, 0.766286988, 0.7957099, 0.799878782, 0.804071378, 0.808288973, 0.812532899, 0.816804538, 0.821105327, 0.82543676, 0.829800396, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.1042901, 0.108436508, 0.112561643, 0.116666667, 0.120752706, 0.124820856, 0.128872179, 0.132907711, 0.136928462, 0.165527834, 0.168676317, 0.731323683, 0.734472166, 0.763071538, 0.767092289, 0.771127821, 0.775179144, 0.779247294, 0.783333333, 0.787438357, 0.791563492, 0.7957099, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.136928462, 0.140935416, 0.144929537, 0.148911767, 0.15288303, 0.156844232, 0.160796265, 0.164740005, 0.168676317, 0.196874499, 0.2, 0.7, 0.703125501, 0.731323683, 0.735259995, 0.739203735, 0.743155768, 0.74711697, 0.751088233, 0.755070463, 0.759064584, 0.763071538, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.168676317, 0.172606053, 0.176530057, 0.180449163, 0.184364199, 0.188275986, 0.19218534, 0.196093075, 0.2, 0.228179409, 0.231323683, 0.668676317, 0.671820591, 0.7, 0.703906925, 0.70781466, 0.711724014, 0.715635801, 0.719550837, 0.723469943, 0.727393947, 0.731323683, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000001, 0.0000001, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.2, 0.203906925, 0.20781466, 0.211724014, 0.215635801, 0.219550837, 0.223469943, 0.227393947, 0.231323683, 0.259864918, 0.263071538, 0.636928462, 0.640135082, 0.668676317, 0.672606053, 0.676530057, 0.680449163, 0.684364199, 0.688275986, 0.69218534, 0.696093075, 0.7, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0.0000001, 0.0000001, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.231323683, 0.235259995, 0.239203735, 0.243155768, 0.24711697, 0.251088233, 0.255070463, 0.259064584, 0.263071538, 0.292391034, 0.2957099, 0.6042901, 0.607608966, 0.636928462, 0.640935416, 0.644929537, 0.648911767, 0.65288303, 0.656844232, 0.660796265, 0.664740005, 0.668676317, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.263071538, 0.267092289, 0.271127821, 0.275179144, 0.279247294, 0.283333333, 0.287438357, 0.291563492, 0.2957099, 0.32630686, 0.329800396, 0.570199604, 0.57369314, 0.6042901, 0.608436508, 0.612561643, 0.616666667, 0.620752706, 0.624820856, 0.628872179, 0.632907711, 0.636928462, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000001, 0.0000001, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.2957099, 0.299878782, 0.304071378, 0.308288973, 0.312532899, 0.316804538, 0.321105327, 0.32543676, 0.329800396, 0.362327281, 0.366080422, 0.533919578, 0.537672719, 0.570199604, 0.57456324, 0.578894673, 0.583195462, 0.587467101, 0.591711027, 0.595928622, 0.600121218, 0.6042901, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.329800396, 0.334197859, 0.338630847, 0.343101134, 0.347610579, 0.352161131, 0.356754836, 0.361393845, 0.366080422, 0.401464131, 0.405602389, 0.494397611, 0.498535869, 0.533919578, 0.538606155, 0.543245164, 0.547838869, 0.552389421, 0.556898866, 0.561369153, 0.565802141, 0.570199604, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.366080422, 0.370816953, 0.375605954, 0.380450087, 0.385352166, 0.390315172, 0.395342269, 0.400436816, 0.405602389, 0.44527482, 0.45, 0.45472518, 0.494397611, 0.499563184, 0.504657731, 0.509684828, 0.514647834, 0.519549913, 0.524394046, 0.529183047, 0.533919578, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.405602389, 0.410842792, 0.416162087, 0.421564608, 0.427054991, 0.432638201, 0.43831956, 0.44410478, 0.45, 0.45589522, 0.46168044, 0.467361799, 0.472945009, 0.478435392, 0.483837913, 0.489157208, 0.494397611, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        ]
    end if
    if count = 23 then
        return [
            { ticks: [0, 0.921069911, 0.92384962, 0.95, 0.97615038, 0.978930089, 1], weights: [0.0000001, 0.0000001, 1, 1, 1, 0.0000001, 0.0000001] }
            { ticks: [0, 0.002998019, 0.005576665, 0.894423335, 0.897001981, 0.921069911, 0.924548161, 0.928063065, 0.931615933, 0.935208136, 0.938841108, 0.94251635, 0.946235432, 0.95, 0.953764568, 0.95748365, 0.961158892, 0.964791864, 0.968384067, 0.971936935, 0.975451839, 0.978930089, 1], weights: [1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1] }
            { ticks: [0, 0.002350599, 0.005576665, 0.028055934, 0.030479924, 0.869520076, 0.871944066, 0.894423335, 0.897649401, 0.900903423, 0.90418634, 0.907499124, 0.910842792, 0.914218403, 0.917627058, 0.921069911, 0.978930089, 0.982372942, 0.985781597, 0.989157208, 0.992500876, 0.99581366, 0.999096577, 1], weights: [0.7847041, 0.875, 1, 0.9999998, 0, 0, 0.9999998, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.7847041] }
            { ticks: [0, 0.005576665, 0.008775673, 0.011948491, 0.01509595, 0.018218852, 0.021317969, 0.024394046, 0.0274478, 0.030479924, 0.051730125, 0.054033871, 0.845966129, 0.848269875, 0.869520076, 0.8725522, 0.875605954, 0.878682031, 0.881781148, 0.88490405, 0.888051509, 0.891224327, 0.894423335, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000001, 0.0000001, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.030479924, 0.033491085, 0.03648193, 0.039453081, 0.042405142, 0.045338696, 0.048254308, 0.051152523, 0.054033871, 0.074326068, 0.07653597, 0.82346403, 0.825673932, 0.845966129, 0.848847477, 0.851745692, 0.854661304, 0.857594858, 0.860546919, 0.86351807, 0.866508915, 0.869520076, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.054033871, 0.056898866, 0.059748006, 0.062581773, 0.065400636, 0.068205051, 0.07099546, 0.073772293, 0.07653597, 0.09608151, 0.098218509, 0.801781491, 0.80391849, 0.82346403, 0.826227707, 0.82900454, 0.831794949, 0.834599364, 0.837418227, 0.840251994, 0.843101134, 0.845966129, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.07653597, 0.079286898, 0.082025473, 0.084752082, 0.087467101, 0.0901709, 0.092863835, 0.095546257, 0.098218509, 0.117187739, 0.119269, 0.780731, 0.782812261, 0.801781491, 0.804453743, 0.807136165, 0.8098291, 0.812532899, 0.815247918, 0.817974527, 0.820713102, 0.82346403, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000002, 0.0000002, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.098218509, 0.100880924, 0.103533829, 0.106177544, 0.108812382, 0.111438649, 0.114056646, 0.116666667, 0.119269, 0.137803849, 0.139843923, 0.760156077, 0.762196151, 0.780731, 0.783333333, 0.785943354, 0.788561351, 0.791187618, 0.793822456, 0.796466171, 0.799119076, 0.801781491, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000001, 0.0000001, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.119269, 0.12186393, 0.124451735, 0.127032687, 0.129607057, 0.132175107, 0.134737098, 0.137293286, 0.139843923, 0.158066708, 0.160078356, 0.739921644, 0.741933292, 0.760156077, 0.762706714, 0.765262902, 0.767824893, 0.770392943, 0.772967313, 0.775548265, 0.77813607, 0.780731, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.139843923, 0.142389259, 0.144929537, 0.147465001, 0.149995888, 0.152522435, 0.155044876, 0.15756344, 0.160078356, 0.178098241, 0.180093061, 0.719906939, 0.721901759, 0.739921644, 0.74243656, 0.744955124, 0.747477565, 0.750004112, 0.752534999, 0.755070463, 0.757610741, 0.760156077, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999998, 0.0000002, 0.0000002, 0.9999998, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.160078356, 0.16258985, 0.165098146, 0.167603465, 0.170106028, 0.172606053, 0.175103757, 0.177599355, 0.180093061, 0.198011071, 0.2, 0.7, 0.701988929, 0.719906939, 0.722400645, 0.724896243, 0.727393947, 0.729893972, 0.732396535, 0.734901854, 0.73741015, 0.739921644, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.180093061, 0.182585089, 0.185075651, 0.187564957, 0.190053218, 0.192540644, 0.195027443, 0.197513826, 0.2, 0.217913192, 0.219906939, 0.680093061, 0.682086808, 0.7, 0.702486174, 0.704972557, 0.707459356, 0.709946782, 0.712435043, 0.714924349, 0.717414911, 0.719906939, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.2, 0.202486174, 0.204972557, 0.207459356, 0.209946782, 0.212435043, 0.214924349, 0.217414911, 0.219906939, 0.237912186, 0.239921644, 0.660078356, 0.662087814, 0.680093061, 0.682585089, 0.685075651, 0.687564957, 0.690053218, 0.692540644, 0.695027443, 0.697513826, 0.7, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.219906939, 0.222400645, 0.224896243, 0.227393947, 0.229893972, 0.232396535, 0.234901854, 0.23741015, 0.239921644, 0.258119396, 0.260156077, 0.639843923, 0.641880604, 0.660078356, 0.66258985, 0.665098146, 0.667603465, 0.670106028, 0.672606053, 0.675103757, 0.677599355, 0.680093061, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.239921644, 0.24243656, 0.244955124, 0.247477565, 0.250004112, 0.252534999, 0.255070463, 0.257610741, 0.260156077, 0.278654477, 0.280731, 0.619269, 0.621345523, 0.639843923, 0.642389259, 0.644929537, 0.647465001, 0.649995888, 0.652522435, 0.655044876, 0.65756344, 0.660078356, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999998, 0, 0, 0.9999998, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.260156077, 0.262706714, 0.265262902, 0.267824893, 0.270392943, 0.272967313, 0.275548265, 0.27813607, 0.280731, 0.299650788, 0.301781491, 0.598218509, 0.600349212, 0.619269, 0.62186393, 0.624451735, 0.627032687, 0.629607057, 0.632175107, 0.634737098, 0.637293286, 0.639843923, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000001, 0.0000001, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.280731, 0.283333333, 0.285943354, 0.288561351, 0.291187618, 0.293822456, 0.296466171, 0.299119076, 0.301781491, 0.321262287, 0.32346403, 0.57653597, 0.578737713, 0.598218509, 0.600880924, 0.603533829, 0.606177544, 0.608812382, 0.611438649, 0.614056646, 0.616666667, 0.619269, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.301781491, 0.304453743, 0.307136165, 0.3098291, 0.312532899, 0.315247918, 0.317974527, 0.320713102, 0.32346403, 0.343672848, 0.345966129, 0.554033871, 0.556327152, 0.57653597, 0.579286898, 0.582025473, 0.584752082, 0.587467101, 0.5901709, 0.592863835, 0.595546257, 0.598218509, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.32346403, 0.326227707, 0.32900454, 0.331794949, 0.334599364, 0.337418227, 0.340251994, 0.343101134, 0.345966129, 0.367109501, 0.369520076, 0.530479924, 0.532890499, 0.554033871, 0.556898866, 0.559748006, 0.562581773, 0.565400636, 0.568205051, 0.57099546, 0.573772293, 0.57653597, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000001, 0.0000001, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.345966129, 0.348847477, 0.351745692, 0.354661304, 0.357594858, 0.360546919, 0.36351807, 0.366508915, 0.369520076, 0.391862006, 0.394423335, 0.505576665, 0.508137994, 0.530479924, 0.533491085, 0.53648193, 0.539453081, 0.542405142, 0.545338696, 0.548254308, 0.551152523, 0.554033871, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0.0000001, 0.0000001, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.369520076, 0.3725522, 0.375605954, 0.378682031, 0.381781148, 0.38490405, 0.388051509, 0.391224327, 0.394423335, 0.418312855, 0.421069911, 0.478930089, 0.481687145, 0.505576665, 0.508775673, 0.511948491, 0.51509595, 0.518218852, 0.521317969, 0.524394046, 0.5274478, 0.530479924, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.394423335, 0.397649401, 0.400903423, 0.40418634, 0.407499124, 0.410842792, 0.414218403, 0.417627058, 0.421069911, 0.446984653, 0.45, 0.453015347, 0.478930089, 0.482372942, 0.485781597, 0.489157208, 0.492500876, 0.49581366, 0.499096577, 0.502350599, 0.505576665, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.421069911, 0.424548161, 0.428063065, 0.431615933, 0.435208136, 0.438841108, 0.44251635, 0.446235432, 0.45, 0.453764568, 0.45748365, 0.461158892, 0.464791864, 0.468384067, 0.471936935, 0.475451839, 0.478930089, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        ]
    end if
    if count = 25 then
        return [
            { ticks: [0, 0.923384735, 0.925949652, 0.95, 0.974050348, 0.976615265, 1], weights: [0, 0, 0.9999999, 1, 0.9999999, 0, 0] }
            { ticks: [0, 0.001269077, 0.898730923, 0.901121375, 0.923384735, 0.926593985, 0.929834669, 0.933107823, 0.936414524, 0.939755896, 0.943133109, 0.946547386, 0.95, 0.953452614, 0.956866891, 0.960244104, 0.963585476, 0.966892177, 0.970165331, 0.973406015, 0.976615265, 0.998878625, 1], weights: [0.5308942, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.5308942] }
            { ticks: [0, 0.001269077, 0.022140479, 0.024394046, 0.875605954, 0.877859521, 0.898730923, 0.901721406, 0.904736369, 0.907776569, 0.910842792, 0.913935855, 0.917056606, 0.920205927, 0.923384735, 0.976615265, 0.979794073, 0.982943394, 0.986064145, 0.989157208, 0.992223431, 0.995263631, 0.998278594, 1], weights: [0.9469535, 1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 0.9469535] }
            { ticks: [0, 0.001269077, 0.00423581, 0.007179496, 0.010100815, 0.013000421, 0.015878947, 0.018737002, 0.021575179, 0.024394046, 0.044167459, 0.046312533, 0.853687467, 0.855832541, 0.875605954, 0.878424821, 0.881262998, 0.884121053, 0.886999579, 0.889899185, 0.892820504, 0.89576419, 0.898730923, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.024394046, 0.027194156, 0.029976043, 0.032740224, 0.0354872, 0.038217456, 0.040931461, 0.043629673, 0.046312533, 0.065213166, 0.067271824, 0.832728176, 0.834786834, 0.853687467, 0.856370327, 0.859068539, 0.861782544, 0.8645128, 0.867259776, 0.870023957, 0.872805844, 0.875605954, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.046312533, 0.048980471, 0.051633905, 0.054273239, 0.056898866, 0.059511171, 0.062110526, 0.064697292, 0.067271824, 0.085477205, 0.087467101, 0.812532899, 0.814522795, 0.832728176, 0.835302708, 0.837889474, 0.840488829, 0.843101134, 0.845726761, 0.848366095, 0.851019529, 0.853687467, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999998, 0.0000002, 0.0000002, 0.9999998, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.067271824, 0.069834463, 0.072385547, 0.074925401, 0.077454343, 0.079972684, 0.082480728, 0.084978771, 0.087467101, 0.10512114, 0.107056794, 0.792943206, 0.79487886, 0.812532899, 0.815021229, 0.817519272, 0.820027316, 0.822545657, 0.825074599, 0.827614453, 0.830165537, 0.832728176, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000001, 0.0000001, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.087467101, 0.089946003, 0.092415752, 0.094876618, 0.097328868, 0.099772758, 0.102208545, 0.104636475, 0.107056794, 0.124279431, 0.126173115, 0.773826885, 0.775720569, 0.792943206, 0.795363525, 0.797791455, 0.800227242, 0.802671132, 0.805123382, 0.807584248, 0.810053997, 0.812532899, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.107056794, 0.10946974, 0.111875548, 0.114274448, 0.116666667, 0.119052426, 0.121431944, 0.123805437, 0.126173115, 0.143067151, 0.144929537, 0.755070463, 0.756932849, 0.773826885, 0.776194563, 0.778568056, 0.780947574, 0.783333333, 0.785725552, 0.788124452, 0.79053026, 0.792943206, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999998, 0, 0, 0.9999998, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.126173115, 0.128535186, 0.130891855, 0.133243324, 0.135589793, 0.137931456, 0.140268507, 0.142601138, 0.144929537, 0.161585649, 0.163426293, 0.736573707, 0.738414351, 0.755070463, 0.757398862, 0.759731493, 0.762068544, 0.764410207, 0.766756676, 0.769108145, 0.771464814, 0.773826885, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999998, 0, 0, 0.9999998, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.144929537, 0.14725389, 0.149574381, 0.151891193, 0.154204504, 0.156514495, 0.15882134, 0.161125215, 0.163426293, 0.179926869, 0.181754587, 0.718245413, 0.720073131, 0.736573707, 0.738874785, 0.74117866, 0.743485505, 0.745795496, 0.748108807, 0.750425619, 0.75274611, 0.755070463, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.163426293, 0.165724746, 0.168020744, 0.170314457, 0.172606053, 0.174895698, 0.177183559, 0.1794698, 0.181754587, 0.198176817, 0.2, 0.7, 0.701823183, 0.718245413, 0.7205302, 0.722816441, 0.725104302, 0.727393947, 0.729685543, 0.731979256, 0.734275254, 0.736573707, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.181754587, 0.184038082, 0.186320448, 0.188601847, 0.190882442, 0.193162394, 0.195441864, 0.197721012, 0.2, 0.216418522, 0.218245413, 0.681754587, 0.683581478, 0.7, 0.702278988, 0.704558136, 0.706837606, 0.709117558, 0.711398153, 0.713679552, 0.715961918, 0.718245413, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0.0000001, 0.0000001, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.2, 0.202278988, 0.204558136, 0.206837606, 0.209117558, 0.211398153, 0.213679552, 0.215961918, 0.218245413, 0.234734743, 0.236573707, 0.663426293, 0.665265257, 0.681754587, 0.684038082, 0.686320448, 0.688601847, 0.690882442, 0.693162394, 0.695441864, 0.697721012, 0.7, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000001, 0.0000001, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.218245413, 0.2205302, 0.222816441, 0.225104302, 0.227393947, 0.229685543, 0.231979256, 0.234275254, 0.236573707, 0.253210666, 0.255070463, 0.644929537, 0.646789334, 0.663426293, 0.665724746, 0.668020744, 0.670314457, 0.672606053, 0.674895698, 0.677183559, 0.6794698, 0.681754587, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.236573707, 0.238874785, 0.24117866, 0.243485505, 0.245795496, 0.248108807, 0.250425619, 0.25274611, 0.255070463, 0.27193679, 0.273826885, 0.626173115, 0.62806321, 0.644929537, 0.64725389, 0.649574381, 0.651891193, 0.654204504, 0.656514495, 0.65882134, 0.661125215, 0.663426293, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0.0000002, 0.0000002, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.255070463, 0.257398862, 0.259731493, 0.262068544, 0.264410207, 0.266756676, 0.269108145, 0.271464814, 0.273826885, 0.291012271, 0.292943206, 0.607056794, 0.608987729, 0.626173115, 0.628535186, 0.630891855, 0.633243324, 0.635589793, 0.637931456, 0.640268507, 0.642601138, 0.644929537, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999998, 0, 0, 0.9999998, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.273826885, 0.276194563, 0.278568056, 0.280947574, 0.283333333, 0.285725552, 0.288124452, 0.29053026, 0.292943206, 0.310549036, 0.312532899, 0.587467101, 0.589450964, 0.607056794, 0.60946974, 0.611875548, 0.614274448, 0.616666667, 0.619052426, 0.621431944, 0.623805437, 0.626173115, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0, 0, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.292943206, 0.295363525, 0.297791455, 0.300227242, 0.302671132, 0.305123382, 0.307584248, 0.310053997, 0.312532899, 0.330677129, 0.332728176, 0.567271824, 0.569322871, 0.587467101, 0.589946003, 0.592415752, 0.594876618, 0.597328868, 0.599772758, 0.602208545, 0.604636475, 0.607056794, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000002, 0.0000002, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.312532899, 0.315021229, 0.317519272, 0.320027316, 0.322545657, 0.325074599, 0.327614453, 0.330165537, 0.332728176, 0.351551943, 0.353687467, 0.546312533, 0.548448057, 0.567271824, 0.569834463, 0.572385547, 0.574925401, 0.577454343, 0.579972684, 0.582480728, 0.584978771, 0.587467101, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.332728176, 0.335302708, 0.337889474, 0.340488829, 0.343101134, 0.345726761, 0.348366095, 0.351019529, 0.353687467, 0.373364391, 0.375605954, 0.524394046, 0.526635609, 0.546312533, 0.548980471, 0.551633905, 0.554273239, 0.556898866, 0.559511171, 0.562110526, 0.564697292, 0.567271824, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000001, 0.0000001, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.353687467, 0.356370327, 0.359068539, 0.361782544, 0.3645128, 0.367259776, 0.370023957, 0.372805844, 0.375605954, 0.396355671, 0.398730923, 0.501269077, 0.503644329, 0.524394046, 0.527194156, 0.529976043, 0.532740224, 0.5354872, 0.538217456, 0.540931461, 0.543629673, 0.546312533, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 1, 0.0000001, 0.0000001, 1, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.375605954, 0.378424821, 0.381262998, 0.384121053, 0.386999579, 0.389899185, 0.392820504, 0.39576419, 0.398730923, 0.4208393, 0.423384735, 0.476615265, 0.4791607, 0.501269077, 0.50423581, 0.507179496, 0.510100815, 0.513000421, 0.515878947, 0.518737002, 0.521575179, 0.524394046, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999998, 0, 0, 0.9999998, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.398730923, 0.401721406, 0.404736369, 0.407776569, 0.410842792, 0.413935855, 0.417056606, 0.420205927, 0.423384735, 0.4472348, 0.45, 0.4527652, 0.476615265, 0.479794073, 0.482943394, 0.486064145, 0.489157208, 0.492223431, 0.495263631, 0.498278594, 0.501269077, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.9999999, 0, 0.9999999, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
            { ticks: [0, 0.423384735, 0.426593985, 0.429834669, 0.433107823, 0.436414524, 0.439755896, 0.443133109, 0.446547386, 0.45, 0.453452614, 0.456866891, 0.460244104, 0.463585476, 0.466892177, 0.470165331, 0.473406015, 0.476615265, 1], weights: [0, 0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1, 0.875, 0.75, 0.625, 0.5, 0.375, 0.25, 0.125, 0, 0] }
        ]
    end if
    return fishWholePoseCurves()
end function

function fishFinValues(swingDeg as float) as object
    toRad = 3.14159265 / 180.0
    values = []
    for i = 0 to 8
        values.push(-swingDeg * toRad * cos(i * 6.2831853 / 8.0))
    end for
    return values
end function

' Extra swinging layers (rig extra_layers, e.g. lionfish dorsal spines): one Poster per
' entry at its draw_order position in the set, swinging in phase with the pectoral fin by
' its own swing_deg (as tools/art/rig.py renders the rig check).
sub fishBuildExtras(set as object, extras as object, drawOrder as object)
    for each extra in set.extras
        set.group.removeChild(extra.poster)
        m.swimAnim.removeChild(extra.interp)
    end for
    set.extras = []
    if extras = invalid or drawOrder = invalid then return

    byName = {}
    for each layer in extras
        byName[layer.name] = layer
    end for
    for i = 0 to drawOrder.count() - 1
        layer = byName[drawOrder[i]]
        if layer <> invalid then
            poster = createObject("roSGNode", "Poster")
            poster.id = m.prefix + set.name + "_" + layer.name
            fishSetLayer(poster, layer)
            set.group.insertChild(poster, i)
            interp = createObject("roSGNode", "FloatFieldInterpolator")
            interp.fieldToInterp = [poster.id + ".rotation"]
            interp.key = set.finInterp.key
            interp.keyValue = fishFinValues(layer.swing_deg)
            m.swimAnim.appendChild(interp)
            set.extras.push({ poster: poster, interp: interp })
        end if
    end for
end sub

' Fins retain their original speed-dependent clock. Explicit tailSpeed updates never
' restart the fin animation; changing swimSpeed does not restart an explicit tail clock.
sub fishStartSwim()
    started = motionTraceDetailBegin()
    periods = fishBeatPeriods(m.top.swimSpeed)
    m.swimAnim.control = "stop"
    m.swimAnim.duration = periods.fin
    m.swimAnim.control = "start"
    m.finPaused = false
    if m.top.tailSpeed < 0 or m.tailPeriod <= 0 then fishRetimeTail()
    onPausedChanged()
    motionTraceDetailEnd("Fin restart", started)
end sub

function fishCurrentTailPhase() as float
    elapsed = 0.0
    if not m.tailPaused then elapsed = m.tailClock.TotalMilliseconds() / 1000.0
    return fishBeatPhase(m.tailPhase, elapsed, m.tailPeriod)
end function

sub fishRetimeTail()
    speed = m.top.tailSpeed
    if speed < 0 then speed = m.top.swimSpeed
    period = fishBeatTailPeriod(speed)
    if m.sets[0].poseAnim <> invalid and m.tailPeriod > 0 and not fishPreviewFrozen() then fishTailStillCheck(speed)
    ' Restarting a visible pose side mid-beat clicks on device. Pose species
    ' follow a 3 s average of tail speed, applied at the next turn swap (which
    ' starts the incoming side anyway) or, if it is 1.8x off, by onTailDefer.
    if m.sets[0].poseAnim <> invalid and m.tailPeriod > 0 and m.slowSpeed >= 0 and not fishPreviewFrozen() then
        fishSlowUpdate()
        m.lastTailSpeed = speed
        return
    end if
    if not fishBeatShouldRetime(m.tailPeriod, period) then return
    fishApplyTailPeriod(period)
    if m.sets[0].poseAnim <> invalid then
        m.slowSpeed = speed
        m.lastTailSpeed = speed
        m.slowClock.mark()
        m.tailDefer.control = "start"
    end if
end sub

function fishTailWantPaused() as boolean
    return m.top.paused or m.tailStill
end function

' A stopped fish holds its tail straight. Pausing keeps the beat's place, so it
' does not restart the pose Animation; it waits for the next straight frame
' (phase 0.2 or 0.7 in the pose tables).
sub fishTailStillCheck(speed as float)
    m.stillSpeed = speed
    if speed > 8.0 then
        m.stillTimer.control = "stop"
        m.stillArmed = false
        if m.tailStill then
            m.tailStill = false
            onPausedChanged()
        end if
    else if speed < 5.0 and not m.tailStill and not m.stillArmed then
        d = 0.2 - fishCurrentTailPhase()
        while d < 0
            d = d + 0.5
        end while
        while d >= 0.5
            d = d - 0.5
        end while
        wait = d * m.tailPeriod
        if wait < 0.05 then wait = 0.05
        m.stillTimer.duration = wait
        m.stillTimer.control = "start"
        m.stillArmed = true
    end if
end sub

sub onStillTimer()
    m.stillArmed = false
    if m.stillSpeed < 0 or m.stillSpeed >= 5.0 or m.tailStill then return
    m.tailStill = true
    onPausedChanged()
end sub

' Exact for the piecewise-constant speed the Fish receives.
sub fishSlowUpdate()
    dt = m.slowClock.TotalMilliseconds() / 1000.0
    m.slowClock.mark()
    m.slowSpeed = m.slowSpeed + (m.lastTailSpeed - m.slowSpeed) * (1.0 - Exp(-dt / 3.0))
end sub

function fishPreviewFrozen() as boolean
    if m.global.hasField("previewFreeze") then return m.global.previewFreeze > 0
    return false
end function

' A large lasting change (cruise to graze) still restarts once.
sub onTailDefer()
    if m.slowSpeed < 0 or m.tailPeriod <= 0 then return
    fishSlowUpdate()
    p = fishBeatTailPeriod(m.slowSpeed)
    ratio = p / m.tailPeriod
    if ratio < 1 then ratio = 1 / ratio
    if ratio >= 1.8 then fishApplyTailPeriod(p)
end sub

sub fishApplyTailPeriod(period as float)
    started = motionTraceDetailBegin()
    phase = fishCurrentTailPhase()
    ' Frozen previews pose the brain during initialization, before the emulator
    ' advances animations to its fixed capture time. Never seed that pose with
    ' machine-dependent elapsed startup time. Live playback retains its phase.
    if m.global.hasField("previewFreeze") then
        if m.global.previewFreeze > 0 then phase = 0.0
    end if
    m.tailPeriod = period
    m.top.tailAppliedPeriod = period
    m.tailPhase = phase
    m.tailClock.mark()
    m.tailPaused = fishTailWantPaused()
    if m.sets[0].poseAnim <> invalid then
        for each set in m.sets
            fishStopPoseSide(set)
            if set.group.visible then fishStartPoseSide(set, phase)
        end for
    else
        m.tailAnim.control = "stop"
        for each set in m.sets
            fishApplyTailCurve(set, phase, period >= 3.25)
        end for
        m.tailAnim.duration = period
        m.tailAnim.control = "start"
        if m.tailPaused then m.tailAnim.control = "pause"
    end if
    motionTraceDetailEnd("Tail retime", started)
end sub

' The hidden facing retains all preloaded upright textures, but runs no
' interpolators. Start it at the current beat on a turn and stop the outgoing
' side when its fade finishes. Pausing preserves phase on all active sides.
sub fishStartPoseSide(set as object, phase as float)
    if set.poseAnim = invalid or set.posePlaying = true or m.tailPeriod <= 0 then return
    started = motionTraceDetailBegin()
    fishTailPoseKeys(set, phase, m.tailPeriod >= 3.25)
    motionTraceDetailEnd("Tail curve keys", started)
    set.poseAnim.duration = m.tailPeriod
    set.poseAnim.control = "start"
    set.posePlaying = true
    if m.tailPaused then set.poseAnim.control = "pause"
end sub

sub fishStopPoseSide(set as object)
    if set.poseAnim = invalid or set.posePlaying <> true then return
    set.poseAnim.control = "stop"
    set.posePlaying = false
end sub

function fishSign(value as integer) as integer
    if value < 0 then return -1
    return 1
end function

function fishReadJson(path as string) as object
    text = ReadAsciiFile(path)
    if text = "" then return invalid
    return ParseJson(text)
end function
