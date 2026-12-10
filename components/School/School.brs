sub init()
    m.fishLayer = m.top.findNode("fishLayer")
    m.timer = m.top.findNode("schoolTimer")
    m.timer.observeField("fire", "onTick")
    m.startTimer = m.top.findNode("schoolStartTimer")
    m.startTimer.observeField("fire", "schoolStart")
    m.items = []
    m.keyCache = {}
end sub

sub onConfigUri()
    if m.items.count() > 0 then return
    text = ReadAsciiFile(m.top.configUri)
    cfg = invalid
    if text <> "" then cfg = ParseJson(text)
    if cfg = invalid then
        print "School ERROR: cannot read config '"; m.top.configUri; "'"
        return
    end if
    ' An unset assocarray field reads as invalid in brs-scenegraph.
    over = m.top.configOverride
    if over <> invalid then
        for each k in over
            cfg[k] = over[k]
        end for
    end if
    rig = ParseJson(ReadAsciiFile("pkg:/config/species/" + cfg.species + ".rig.json"))
    if rig = invalid then
        print "School ERROR: cannot read rig for species '"; cfg.species; "'"
        return
    end if
    m.cfg = cfg
    m.cfg.gentleMotion = m.top.gentleMotion
    m.lane = cfg.lane
    m.ellipses = cfg.ellipses
    ' The steering anchor is the rig's mirror centre, so turns pivot on the tracked point.
    m.anchor = rig.mirror_center
    m.speed = schoolPreviewSpeed()

    seed = schoolSeed() + m.top.seedSalt * 1000003
    m.seed = seed
    m.school = schoolNew(cfg, seed, m.lane, m.ellipses)
    if m.school = invalid then
        print "School ERROR: no free spawn for seed "; seed
        return
    end if
    print "SCHOOL seed="; seed; " fish="; cfg.count; " speed="; m.speed

    if not m.global.hasField("schoolSerial") then m.global.addFields({ schoolSerial: 0 })
    m.global.schoolSerial = m.global.schoolSerial + 1
    prefix = "school" + m.global.schoolSerial.toStr() + "_"
    ' Two movers take turns: the next path is written into the idle one a tick
    ' before the segment boundary, so the boundary tick only starts and stops.
    m.movers = []
    for each suffix in ["move", "moveB"]
        mover = m.top.createChild("Animation")
        mover.id = prefix + suffix
        mover.repeat = false
        mover.easeFunction = "linear"
        m.movers.push(mover)
    end for
    m.moverDurations = [-1.0, -1.0]
    m.active = 0
    for i = 0 to m.school.members.count() - 1
        m.items.push(schoolBuildFish(prefix, i, m.school.members[i]))
    end for

    freeze = 0.0
    if m.global.hasField("previewFreeze") then freeze = m.global.previewFreeze
    if freeze > 0 then
        schoolPose(Int(freeze * m.speed / cfg.tick))
        return
    end if
    if m.top.staggerStart then
        ' Offset only this school's clock, never its member paths. This
        ' keeps both schools from replacing every mover on the same frame.
        m.startTimer.duration = cfg.tick * cfg.segSteps / (2.0 * m.speed)
        m.startTimer.control = "start"
    else
        schoolStart()
    end if
end sub

sub schoolStart()
    if m.clock <> invalid then return
    m.clock = CreateObject("roTimespan")
    m.visualLane = 0
    m.discardedTicks = 0
    m.tick = -1
    m.prepared = []
    m.issueLead = 0.0
    m.staged = invalid
    schoolAdvance(0)
    m.timer.control = "start"
end sub

sub schoolStop()
    m.startTimer.control = "stop"
    m.timer.control = "stop"
    if m.movers <> invalid then
        for each mover in m.movers
            mover.control = "stop"
        end for
    end if
end sub

' One Fish and one reused interpolator per mover, created once per member.
' Every member is on the active mover, so all share the same rendered clock.
' Facing is set before species so the spawn does not play a turn.
function schoolBuildFish(prefix as string, i as integer, member as object) as object
    node = m.fishLayer.createChild("Fish")
    node.id = prefix + "fish" + i.toStr()
    node.facing = member.facing
    node.swimSpeed = member.speed
    node.tailSpeed = member.speed
    node.gentleMotion = m.top.gentleMotion
    node.instantTurn = m.top.instantTurn
    ' Members turn up to about a third of a second apart, so a reversal ripples
    ' through the school instead of every fish flipping on the same frame.
    node.turnDelay = ((i * 7) mod 9) * 0.045
    node.blinkSeed = m.seed + 7919 * (i + 1)
    node.species = m.cfg.species
    laneStyleFish(node, m.anchor, m.top.fishScale, m.top.fishTint)
    node.translation = schoolToTranslation(member.agent.x, member.agent.y)
    interps = []
    for each mover in m.movers
        interp = mover.createChild("Vector2DFieldInterpolator")
        interp.id = mover.id + "Interp" + i.toStr()
        interp.fieldToInterp = [node.id + ".translation"]
        interps.push(interp)
    end for
    return { member: member, node: node, interps: interps, keyCounts: [-1, -1], speed: member.speed }
end function

sub onTick()
    started = motionTraceBegin()
    onTickTraced()
    motionTraceEnd("School update", started)
end sub

sub onTickTraced()
    wallTarget = Int(m.clock.TotalMilliseconds() * m.speed / 1000.0 / m.cfg.tick)
    cap = m.cfg.maxCatchUpTicks
    if not m.global.hasField("previewSpeed") and cap > 4 then cap = 4
    catchUp = motionCatchUp(wallTarget, m.tick, m.discardedTicks, cap, not m.global.hasField("previewSpeed"))
    m.discardedTicks = catchUp.discarded
    target = catchUp.target
    m.tickSeconds = m.clock.TotalMilliseconds() / 1000.0
    m.schoolCut = false
    if target > m.tick then schoolAdvance(target)
    ' Staging rebuilds every path and a boundary moves every member's speed and
    ' facing; leave the synchronous fin/tail/facing setters to the next tick.
    if not m.schoolCut then schoolVisualTick(m.clock.TotalMilliseconds() / 1000.0)
end sub

' Keep the collision-checked position animation synchronized. Only distribute
' visual setters that can synchronously rebuild fin/tail SceneGraph animations.
sub schoolVisualTick(seconds as float)
    ' Each tail retime rebuilds keys and restarts its Animation synchronously;
    ' a handoff moves every member's target at once, so serve one per tick.
    available = true
    lane = m.visualLane
    m.visualLane = (lane + 1) mod 2
    for i = lane to m.items.count() - 1 step 2
        item = m.items[i]
        appearanceStarted = motionTraceDetailBegin()
        facing = item.member.facing
        if item.node.facing <> facing then item.node.facing = facing
        if item.speed <> item.member.speed then
            item.speed = item.member.speed
            item.node.swimSpeed = item.speed
        end if
        motionTraceDetailEnd("School speed and facing", appearanceStarted)
        dt = seconds
        if item.tailSampleTime <> invalid then dt = seconds - item.tailSampleTime
        item.tailSampleTime = seconds
        tailStarted = motionTraceDetailBegin()
        if motionDriveTail(item, seconds, dt, available) then available = false
        motionTraceDetailEnd("School tail drive", tailStarted)
    end for
end sub

' Runs every school tick up to `target` in order (one sub-step each), then, when a
' segment started on the way, writes every mover once from the sub-step reached at target.
sub schoolAdvance(target as integer)
    steeringStarted = motionTraceBegin()
    cut = false
    for now = m.tick + 1 to target
        if schoolTick(m.school, m.cfg, m.lane, m.ellipses, now) then cut = true
    end for
    motionTraceEnd("School steering", steeringStarted)
    m.tick = target
    if cut then
        m.schoolCut = true
        if schoolStagedFits(target) then
            schoolSwap()
        else
            fallbackStarted = motionTraceBegin()
            schoolRenderPaths(target)
            schoolIssue(target)
            motionTraceEnd("School fallback", fallbackStarted)
        end if
        m.staged = invalid
        m.prepared = []
    else
        schoolPrepareNext()
        if target + 1 = m.school.segStart + m.school.segSteps then schoolStage(target + 1)
    end if
    m.top.holdCount = m.school.holds
    m.top.sceneTime = target * m.cfg.tick
end sub

' Run at most one extra simulation step or a small batch of curve builds
' on a normal tick. The live boundary still bridges from the displayed
' positions and runs the exact spacing guard before installing movers.
sub schoolPrepareNext()
    if m.prepared.count() = m.items.count() then return
    started = motionTraceBegin()
    ready = schoolPrimeNext(m.school, m.cfg, m.lane, m.ellipses)
    if ready then
        m.preparedStart = m.school.segStart + m.school.segSteps
        startIndex = m.prepared.count()
        endIndex = startIndex + 2
        if endIndex >= m.items.count() then endIndex = m.items.count() - 1
        for i = startIndex to endIndex
            points = m.items[i].member.points
            m.prepared.push(motionPrepareStaticPath(points, m.ellipses, true))
        end for
    end if
    motionTraceEnd("School prepare", started)
end sub

sub schoolRenderPaths(now as integer)
    started = motionTraceBegin()
    schoolRenderPathsTraced(now)
    motionTraceEnd("School paths", started)
end sub

sub schoolRenderPathsTraced(now as integer)
    offset = now - m.school.segStart
    remain = m.school.segSteps - offset
    segs = []
    for each item in m.items
        points = []
        for k = 0 to remain
            points.push(item.member.seg[offset + k])
        end for
        segs.push(points)
    end for
    ' Start from where the running mover will be when the new one starts, not
    ' from the last presented frame: Roku clocks a restarted Animation from the
    ' start call, so a drawn-position start loses part of a frame every handoff.
    m.pathEvalSeconds = m.clock.TotalMilliseconds() / 1000.0
    usePrepared = offset = 0 and m.preparedStart = m.school.segStart
    rounded = schoolBuildPaths(segs, usePrepared, m.pathEvalSeconds + m.issueLead, remain * m.cfg.tick / m.speed)
    for i = 0 to m.items.count() - 1
        m.items[i].renderPath = rounded[i]
    end for
end sub

' Bridged, spacing-checked render paths for segs (one point list per member),
' each starting where the running mover will be at evalSeconds.
function schoolBuildPaths(segs as object, usePrepared as boolean, evalSeconds as float, duration as float) as object
    originals = []
    drawnPoints = []
    nearby = []
    rounded = []
    nowSeconds = m.clock.TotalMilliseconds() / 1000.0
    for i = 0 to m.items.count() - 1
        item = m.items[i]
        points = segs[i]
        originals.push(points)
        drawn = item.node.translation
        current = [drawn[0] + m.anchor[0], drawn[1] + m.anchor[1]]
        shown = schoolMoverAt(item, nowSeconds)
        if shown <> invalid then
            ' A paused or externally moved mover keeps the displayed start.
            if Abs(shown[0] - current[0]) + Abs(shown[1] - current[1]) <= 12 then current = schoolMoverAt(item, evalSeconds)
        end if
        relevant = invalid
        drawnPoints.push(current)
        ' Catch-up can cross a boundary before its prep completes or can
        ' resume partway into it; the original render path handles both.
        smooth = invalid
        if usePrepared and i < m.prepared.count() then
            prepared = m.prepared[i]
            smooth = prepared.rounded
            if motionPreparedCovers(points[0], current) then relevant = prepared.nearby
        end if
        if relevant = invalid then relevant = motionRelevantEllipses(points, current, m.ellipses)
        nearby.push(relevant)
        if smooth = invalid then smooth = motionSmoothPath(points, relevant, true)
        smooth = motionBridge(smooth, current, relevant, duration)
        rounded.push(smooth)
    end for
    spacingStarted = motionTraceBegin()
    if not motionSchoolClear(rounded, m.cfg.minDist) then
        ' A rendered curve can violate the group's exact spacing guard even
        ' though the raw navigation path is safe. Try reconnecting the raw
        ' paths to the displayed positions before allowing an abrupt snap.
        rounded = motionSchoolFallback(originals, drawnPoints, nearby, duration, m.cfg.minDist)
    end if
    motionTraceEnd("School spacing", spacingStarted)
    return rounded
end function

' The tick before a boundary: write the next segment into the idle mover,
' starting where the active mover will be on the boundary tick.
sub schoolStage(boundary as integer)
    m.staged = invalid
    if m.preparedStart <> boundary then return
    if m.school.simTick <> boundary + m.cfg.segSteps then return
    started = motionTraceBegin()
    m.schoolCut = true
    predicted = m.tickSeconds + m.timer.duration
    duration = m.cfg.segSteps * m.cfg.tick / m.speed
    segs = []
    for each item in m.items
        segs.push(item.member.points)
    end for
    rounded = schoolBuildPaths(segs, true, predicted, duration)
    idle = 1 - m.active
    values = []
    for i = 0 to m.items.count() - 1
        values.push(schoolWriteKeys(idle, m.items[i], rounded[i], duration))
    end for
    m.staged = { boundary: boundary, predicted: predicted, duration: duration, values: values }
    motionTraceEnd("School stage", started)
end sub

' The staged path is used only when the boundary tick lands close enough to
' the predicted start that its first point still matches the running mover.
function schoolStagedFits(target as integer) as boolean
    if m.staged = invalid then return false
    if m.staged.boundary <> target or m.school.segStart <> target then return false
    return Abs(m.tickSeconds - m.staged.predicted) <= 0.025
end function

sub schoolSwap()
    started = motionTraceBegin()
    idle = 1 - m.active
    m.movers[idle].control = "start"
    m.movers[m.active].control = "stop"
    m.active = idle
    seconds = m.clock.TotalMilliseconds() / 1000.0
    for i = 0 to m.items.count() - 1
        item = m.items[i]
        motionTraceHandoff("School", item, m.clock)
        item.motionPoints = m.staged.values[i]
        item.motionDuration = m.staged.duration
        item.motionDart = false
        item.motionStart = seconds
    end for
    motionTraceEnd("School handoff", started)
end sub

sub schoolIssue(now as integer)
    remain = m.school.segSteps - (now - m.school.segStart)
    if remain < 1 then return
    started = motionTraceBegin()
    keysStarted = motionTraceDetailBegin()
    idle = 1 - m.active
    duration = remain * m.cfg.tick / m.speed
    values = []
    for each item in m.items
        values.push(schoolWriteKeys(idle, item, item.renderPath, duration))
    end for
    seconds = m.clock.TotalMilliseconds() / 1000.0
    m.movers[idle].control = "start"
    m.movers[m.active].control = "stop"
    m.active = idle
    if m.pathEvalSeconds <> invalid then
        lead = seconds - m.pathEvalSeconds
        if lead < 0 then lead = 0
        if lead > 0.025 then lead = 0.025
        m.issueLead = lead
        leadStarted = motionTraceBegin()
        if leadStarted >= 0 then motionTraceEnd("School issue lead", leadStarted - Int(lead * 1000 + 0.5))
    end if
    motionTraceDetailEnd("School mover publish", keysStarted)
    for i = 0 to m.items.count() - 1
        item = m.items[i]
        motionTraceHandoff("School", item, m.clock)
        item.motionPoints = values[i]
        item.motionDuration = duration
        item.motionDart = false
        item.motionStart = seconds
    end for
    motionTraceEnd("School handoff", started)
end sub

' Writes one member's keys into mover `index` (stopped) and returns the values;
' the caller publishes them to the item when that mover starts.
function schoolWriteKeys(index as integer, item as object, points as object, duration as float) as object
    if m.moverDurations[index] <> duration then
        m.movers[index].duration = duration
        m.moverDurations[index] = duration
    end if
    count = points.count()
    keyId = count.toStr()
    if m.keyCache[keyId] = invalid then
        keys = []
        for k = 0 to count - 1
            keys.push(k / (count - 1))
        end for
        m.keyCache[keyId] = keys
    end if
    values = []
    for each point in points
        values.push(schoolToTranslation(point[0], point[1]))
    end for
    interp = item.interps[index]
    if item.keyCounts[index] <> count then
        interp.key = m.keyCache[keyId]
        item.keyCounts[index] = count
    end if
    interp.keyValue = values
    return values
end function

' Preview ?freeze: run the logic to tick `last` at once and pose every member where its
' segment is at that tick, with no mover running, so the frozen frame depends only on
' seed and freeze time.
sub schoolPose(last as integer)
    for now = 0 to last
        schoolTick(m.school, m.cfg, m.lane, m.ellipses, now)
    end for
    f = (last - m.school.segStart) / m.school.segSteps
    for each item in m.items
        points = motionSmoothPath(item.member.seg, m.ellipses, true)
        p = schoolPolylineAt(points, f)
        item.node.translation = schoolToTranslation(p[0], p[1])
        item.node.facing = item.member.facing
        item.node.swimSpeed = item.member.speed
        item.node.tailSpeed = motionPathSpeed(points, (last - m.school.segStart) * m.cfg.tick, m.school.segSteps * m.cfg.tick, false) * m.speed
    end for
    m.top.sceneTime = last * m.cfg.tick
    print "SCHOOL posed t="; m.top.sceneTime
end sub

' Scene-space point of the running mover at wall time `seconds`, from the
' keys it was issued with (uniform keys, linear ease); invalid before the first.
function schoolMoverAt(item as object, seconds as float) as object
    if item.motionPoints = invalid or item.motionStart = invalid then return invalid
    if item.motionDuration = invalid or item.motionDuration <= 0 then return invalid
    f = (seconds - item.motionStart) / item.motionDuration
    if f < 0 then f = 0
    p = schoolPolylineAt(item.motionPoints, f)
    return [p[0] + m.anchor[0], p[1] + m.anchor[1]]
end function

function schoolToTranslation(x as float, y as float) as object
    return [x - m.anchor[0], y - m.anchor[1]]
end function

' ?seed in the preview, otherwise derived from the wall clock.
function schoolSeed() as integer
    if m.global.hasField("previewSeed") and m.global.previewSeed > 0 then return m.global.previewSeed
    now = CreateObject("roDateTime")
    return now.AsSeconds() + now.GetMilliseconds() * 7919
end function

' Scene-time scale: ?speed in the preview, 1 on the device.
function schoolPreviewSpeed() as float
    if m.global.hasField("previewSpeed") and m.global.previewSpeed > 0 then return m.global.previewSpeed
    return 1.0
end function
