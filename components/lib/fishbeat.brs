' Shared by every rig, including individuals, both schools, and the arch swimmer.
' Keep deterministic variation so nearby fish do not turn in lockstep.
function fishTurnDuration(serial as integer) as float
    return 1.2 + ((serial * 37) mod 21) / 100.0
end function

function fishGentleTurnDuration(serial as integer, gentle as boolean) as float
    base = fishTurnDuration(serial)
    if gentle then return base * 1.45
    return base
end function

' Fins keep their original timing. Tails follow actual travel speed independently.
function fishBeatPeriods(speed as float) as object
    finSpeed = speed
    if finSpeed < 1 then finSpeed = 1
    period = 60.0 / finSpeed
    if period < 0.35 then period = 0.35
    if period > 3.0 then period = 3.0
    return { fin: period, tail: fishBeatTailPeriod(speed) }
end function

function fishBeatTailPeriod(speed as float) as float
    if speed < 0 then speed = 0
    frequency = 0.12 + speed / 140.0
    if frequency > 2.1 then frequency = 2.1
    return 1.0 / frequency
end function

' Elapsed wall time, not callback count, advances the continuous phase.
function fishBeatPhase(phase as float, elapsed as float, period as float) as float
    if elapsed > 0 and period > 0 then phase = phase + elapsed / period
    phase = phase - Int(phase)
    if phase < 0 then phase = phase + 1
    return phase
end function

' Vary the stroke/recovery split slightly per fish. The same fish uses the
' same timing for both facings so a turn can inherit its visible pose.
function fishBeatPoseBias(serial as integer) as float
    magnitude = 0.05 + ((serial * 7) mod 5) * 0.005
    if serial mod 2 = 0 then return -magnitude
    return magnitude
end function

' Warp only the authored pose times, never the sprite/opacity values. This
' monotone bump has zero offset and equal slope on both sides of the loop
' seam, keeping a full beat's duration and preserving the pose order.
function fishBeatPoseTime(tick as float, bias as float) as float
    edge = tick * (1.0 - tick)
    return tick + bias * 16.0 * edge * edge
end function

function fishBeatPoseCurves(curves as object, bias as float) as object
    for each curve in curves
        for i = 1 to curve.ticks.count() - 2
            curve.ticks[i] = fishBeatPoseTime(curve.ticks[i], bias)
        end for
    end for
    return curves
end function

' The straight poses used to be exactly a half-beat apart. Compare both
' warped crossings when parking a nearly stationary fish.
function fishBeatNextStraight(phase as float, bias as float) as float
    first = fishBeatPoseTime(0.2, bias) - phase
    second = fishBeatPoseTime(0.7, bias) - phase
    if first < 0.0 then first = first + 1.0
    if second < 0.0 then second = second + 1.0
    if first < second then return first
    return second
end function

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

function fishBeatShouldRetime(previous as float, nextPeriod as float) as boolean
    if previous <= 0 then return true
    return Abs(nextPeriod - previous) / previous >= 0.1
end function

' Rotate the same piecewise sine curve, preserving its interpolated start value.
' Both rotation and foreshortening use 16 subdivisions; no Animation fraction write.
function fishBeatTailCurve(phase as float, amplitude as float, depth as float) as object
    phase = fishBeatPhase(phase, 0, 1)
    steps = 16
    keys = [0.0]
    rotations = []
    scales = []
    start = fishBeatTailSample(phase, amplitude, depth)
    rotations.push(start.rotation)
    scales.push(start.scale)
    first = Int(phase * steps) + 1
    for i = first to first + steps - 1
        key = i / steps - phase
        if key < 1.0 then
            sample = fishBeatTailSample(i / steps, amplitude, depth)
            keys.push(key)
            rotations.push(sample.rotation)
            scales.push(sample.scale)
        end if
    end for
    keys.push(1.0)
    rotations.push(start.rotation)
    scales.push(start.scale)
    return { keys: keys, rotations: rotations, scales: scales }
end function

' Match linear interpolation between canonical sine knots, including sin-squared sway.
function fishBeatTailSample(phase as float, amplitude as float, depth as float) as object
    phase = fishBeatPhase(phase, 0, 1)
    x = phase * 16
    i = Int(x)
    u = x - i
    a = Sin(i * 6.2831853 / 16)
    b = Sin((i + 1) * 6.2831853 / 16)
    return {
        rotation: amplitude * (a + (b - a) * u)
        scale: [1.0 - depth * (a * a + (b * b - a * a) * u), 1.0]
    }
end function

' Resume on an already running Roku Animation restarts it. Emit only transitions.
function fishBeatPauseAction(wasPaused as boolean, wantPaused as boolean) as string
    if wasPaused = wantPaused then return ""
    if wantPaused then return "pause"
    return "resume"
end function
