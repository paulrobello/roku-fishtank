' Render-only smoothing: steering decisions and original waypoint times stay intact.
' Monotone Hermite curves cannot overshoot either coordinate's span endpoints.
function motionTangent(a as float, b as float) as float
    if a * b <= 0 then return 0.0
    return 2.0 * a * b / (a + b)
end function

' Monotone smoothing stays in the waypoint bounds. A handoff adds at most the
' full displayed-start offset on each axis. Keep obstacles touching that union,
' with extra room for steerSkin and float rounding before exact chord checks.
function motionRelevantEllipses(points as object, current as object, ellipses as object, pad = 0.0 as float) as object
    first = points[0]
    left = first[0]
    right = first[0]
    top = first[1]
    bottom = first[1]
    for each p in points
        if p[0] < left then left = p[0]
        if p[0] > right then right = p[0]
        if p[1] < top then top = p[1]
        if p[1] > bottom then bottom = p[1]
    end for
    dx = current[0] - first[0]
    dy = current[1] - first[1]
    if dx < 0 then left += dx else right += dx
    if dy < 0 then top += dy else bottom += dy
    left -= pad
    right += pad
    top -= pad
    bottom += pad
    relevant = []
    for each e in ellipses
        rx = e.rx * 1.001
        ry = e.ry * 1.001
        if left <= e.cx + rx and right >= e.cx - rx and top <= e.cy + ry and bottom >= e.cy - ry then relevant.push(e)
    end for
    return relevant
end function

' Solo fish use the same conservative path filter as the school. Keep all
' exact chord checks near obstacles and leave dart samples at their native rate.
function motionFishRenderPath(points as object, current as object, ellipses as object, duration as float, dart as boolean, dartEase as boolean) as object
    relevant = motionRelevantEllipses(points, current, ellipses)
    if not dart then points = motionSmoothPath(points, relevant)
    return motionBridge(points, current, relevant, duration, dartEase)
end function

' Prefilter a small envelope around the next path. Any larger live-position
' correction re-filters against the full obstacle list before bridging.
function motionPrepareStaticPath(points as object, ellipses as object, halfSamples as boolean) as object
    nearby = motionRelevantEllipses(points, points[0], ellipses, 2.0)
    return { rounded: motionSmoothPath(points, nearby, halfSamples), nearby: nearby }
end function

function motionPreparedCovers(start as object, current as object) as boolean
    return Abs(start[0] - current[0]) <= 2.0 and Abs(start[1] - current[1]) <= 2.0
end function

' Four linear render samples per steering interval (31.25 ms at the usual 8 Hz).
' Test every rendered chord; unsafe rounded spans retain the approved straight path.
function motionSmoothPath(points as object, ellipses as object, halfSamples = false as boolean) as object
    out = [[points[0][0], points[0][1]]]
    checkObstacles = ellipses.count() > 0
    last = points.count() - 1
    for i = 0 to last - 1
        a = points[i]
        b = points[i + 1]
        before = a
        after = b
        if i > 0 then before = points[i - 1]
        if i + 1 < last then after = points[i + 2]
        ax = a[0]
        ay = a[1]
        bx = b[0]
        by = b[1]
        dx = bx - ax
        dy = by - ay
        max0 = dx
        may0 = dy
        mbx = dx
        mby = dy
        if i > 0 then
            max0 = motionTangent(ax - before[0], dx)
            may0 = motionTangent(ay - before[1], dy)
        end if
        if i + 1 < last then
            mbx = motionTangent(dx, after[0] - bx)
            mby = motionTangent(dy, after[1] - by)
        end if
        ' Hermite basis at fixed quarter-steps. The fourth sample is the
        ' original endpoint. No per-coordinate calls or tangent scratch arrays.
        p2 = [0.5 * ax + 0.125 * max0 + 0.5 * bx - 0.125 * mbx, 0.5 * ay + 0.125 * may0 + 0.5 * by - 0.125 * mby]
        if halfSamples then
            ' School movers interpolate natively on every rendered frame.
            ' Two checked chords per steering tick halve per-school key data.
            if checkObstacles then
                if steerFirstHit(ellipses, ax, ay, p2[0], p2[1]) >= 0 or steerFirstHit(ellipses, p2[0], p2[1], bx, by) >= 0 then
                    p2 = [ax + dx * 0.5, ay + dy * 0.5]
                end if
            end if
            out.push(p2)
            out.push(b)
        else
            p1 = [0.84375 * ax + 0.140625 * max0 + 0.15625 * bx - 0.046875 * mbx, 0.84375 * ay + 0.140625 * may0 + 0.15625 * by - 0.046875 * mby]
            p3 = [0.15625 * ax + 0.046875 * max0 + 0.84375 * bx - 0.140625 * mbx, 0.15625 * ay + 0.046875 * may0 + 0.84375 * by - 0.140625 * mby]
            safe = true
            if checkObstacles then
                if steerFirstHit(ellipses, ax, ay, p1[0], p1[1]) >= 0 then safe = false
                if safe and steerFirstHit(ellipses, p1[0], p1[1], p2[0], p2[1]) >= 0 then safe = false
                if safe and steerFirstHit(ellipses, p2[0], p2[1], p3[0], p3[1]) >= 0 then safe = false
                if safe and steerFirstHit(ellipses, p3[0], p3[1], bx, by) >= 0 then safe = false
            end if
            if safe then
                out.push(p1)
                out.push(p2)
                out.push(p3)
            else
                for n = 1 to 3
                    u = n / 4.0
                    out.push([ax + dx * u, ay + dy * u])
                end for
            end if
            out.push(b)
        end if
    end for
    return out
end function

' Reconcile render/simulation clock disagreement gradually, not in one 31 ms chord.
' A smoothstep offset starts at the displayed position and vanishes over 350 ms.
' Check every changed chord; if the correction is unsafe keep the approved path.
function motionBridge(points as object, current as object, ellipses as object, duration as float, dart = false as boolean) as object
    if points.count() < 2 or duration <= 0 then return points
    dx = current[0] - points[0][0]
    dy = current[1] - points[0][1]
    if Abs(dx) + Abs(dy) < 0.001 then return points
    blend = 0.35
    if duration < blend then blend = duration
    corrected = []
    checkObstacles = ellipses.count() > 0
    last = points.count() - 1
    for i = 0 to last
        fraction = i / last
        elapsed = duration * fraction
        if dart then elapsed = duration * (1.0 - (1.0 - fraction) ^ (1.0 / 3.0))
        u = elapsed / blend
        if u > 1 then u = 1
        weight = 1.0 - u * u * (3.0 - 2.0 * u)
        p = [points[i][0] + dx * weight, points[i][1] + dy * weight]
        if checkObstacles and i > 0 then
            previous = corrected[i - 1]
            if steerFirstHit(ellipses, previous[0], previous[1], p[0], p[1]) >= 0 then return points
        end if
        corrected.push(p)
    end for
    return corrected
end function

' Instantaneous speed of the rendered polyline in local pixels per wall second.
' Includes outCubic's derivative, so the tail slows as a dart coasts to a stop.
function motionPathSpeed(points as object, elapsed as float, duration as float, dart as boolean) as float
    count = points.count() - 1
    if count < 1 or duration <= 0 or elapsed >= duration then return 0.0
    f = elapsed / duration
    if f < 0 then f = 0
    rate = 1.0
    if dart then
        rate = 3.0 * (1.0 - f) * (1.0 - f)
        f = 1.0 - (1.0 - f) ^ 3
    end if
    i = Int(f * count)
    if i >= count then i = count - 1
    dx = points[i + 1][0] - points[i][0]
    dy = points[i + 1][1] - points[i][1]
    return Sqr(dx * dx + dy * dy) * count / duration * rate
end function

' Exponential response uses elapsed time, not a fixed per-frame multiplier.
function motionFollowSpeed(previous as float, target as float, seconds as float) as float
    if seconds <= 0 then return previous
    tau = 0.45
    if target > previous then tau = 0.18
    return previous + (target - previous) * (1.0 - Exp(-seconds / tau))
end function

' Called by the existing shared brain/school timer: no per-fish timer is added.
' Derive velocity from the actual issued path, not camera/lane transforms or buckets.
function motionDriveTail(item as object, seconds as float, dt as float, allowRetime = true as boolean) as boolean
    if item.motionPoints = invalid then return false
    target = motionPathSpeed(item.motionPoints, seconds - item.motionStart, item.motionDuration, item.motionDart)
    return motionSubmitTailSpeed(item, target, dt, allowRetime)
end function

' Keep the smoothing cursor separate from the published speed. The Fish
' component already ignores changes below its period threshold, so do not send
' those samples through SceneGraph at all. Seed from the actual applied period.
function motionSubmitTailSpeed(item as object, target as float, dt as float, allowRetime = true as boolean) as boolean
    if item.tailSmoothed = invalid then
        item.tailSmoothed = item.node.tailSpeed
        if item.tailSmoothed < 0 then item.tailSmoothed = target
        item.tailSentPeriod = item.node.tailAppliedPeriod
    end if
    sample = motionFollowSpeed(item.tailSmoothed, target, dt)
    item.tailSmoothed = sample
    period = fishBeatTailPeriod(sample)
    if allowRetime and fishBeatShouldRetime(item.tailSentPeriod, period) then
        item.tailSentPeriod = period
        item.node.tailSpeed = sample
        return true
    end if
    return false
end function

' Check school spacing over every rendered interval, including between sample times.
' Relative motion is linear on each chord; its closest approach has a closed form.
function motionSchoolClear(paths as object, minimum as float) as boolean
    min2 = minimum * minimum
    for i = 0 to paths.count() - 2
        pathA = paths[i]
        last = pathA.count() - 1
        for j = i + 1 to paths.count() - 1
            pathB = paths[j]
            a = pathA[0]
            b = pathB[0]
            ax = a[0] - b[0]
            ay = a[1] - b[1]
            for k = 1 to last
                a = pathA[k]
                b = pathB[k]
                bx = a[0] - b[0]
                by = a[1] - b[1]
                ' A relative chord entirely beyond any side of the minimum
                ' distance square cannot cross the forbidden circle.
                separated = (ax > minimum and bx > minimum) or (ax < -minimum and bx < -minimum) or (ay > minimum and by > minimum) or (ay < -minimum and by < -minimum)
                if not separated then
                    dx = bx - ax
                    dy = by - ay
                    dd = dx * dx + dy * dy
                    f = 0.0
                    if dd > 0 then f = - (ax * dx + ay * dy) / dd
                    if f < 0 then f = 0
                    if f > 1 then f = 1
                    x = ax + dx * f
                    y = ay + dy * f
                    if x * x + y * y < min2 then return false
                end if
                ax = bx
                ay = by
            end for
        end for
    end for
    return true
end function

function motionSchoolFallback(originals as object, drawn as object, nearby as object, duration as float, minimum as float) as object
    connected = []
    for i = 0 to originals.count() - 1
        points = motionBridge(originals[i], drawn[i], nearby[i], duration)
        ' The obstacle guard may decline to bridge a member. Do not mix a
        ' snapping member with adjusted paths for the rest of its school.
        if Abs(points[0][0] - drawn[i][0]) + Abs(points[0][1] - drawn[i][1]) > 0.001 then return originals
        connected.push(points)
    end for
    if motionSchoolClear(connected, minimum) then return connected
    return originals
end function

' Preserve sequential simulation ticks while discarding excessive live wall-clock
' debt. A preview may retain debt so its deterministic timeline can catch up.
function motionCatchUp(wallTarget as integer, current as integer, discarded as integer, cap as integer, live as boolean) as object
    target = wallTarget - discarded
    if target - current > cap then
        if live then discarded += target - current - cap
        target = current + cap
    end if
    return { target: target, discarded: discarded }
end function
