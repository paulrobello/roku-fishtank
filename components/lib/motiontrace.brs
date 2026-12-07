' No timers, cross-component calls, allocations or writes on an unarmed run.
function motionTraceBegin() as integer
    if not m.global.hasField("reefMotionTraceSink") then return -1
    return m.global.reefMotionTraceSink.callFunc("traceNow")
end function

sub motionTraceEnd(label as string, started as integer)
    if started < 0 then return
    m.global.reefMotionTraceSink.callFunc("traceSpan", label, started)
end sub

sub motionTraceHandoff(label as string, item as object, clock as object)
    if not m.global.hasField("reefMotionTraceSink") then return
    if item.motionStart = invalid then return
    seconds = clock.totalMilliseconds() / 1000.0
    lateMs = Int((seconds - item.motionStart - item.motionDuration) * 1000 + 0.5)
    m.global.reefMotionTraceSink.callFunc("traceHandoff", label, lateMs)
end sub

' Additional probes only run in the detailed development sample.
function motionTraceDetailBegin() as integer
    if not m.global.hasField("reefMotionDeep") then return -1
    if not m.global.reefMotionDeep then return -1
    return m.global.reefMotionTraceSink.callFunc("traceNow")
end function

sub motionTraceDetailEnd(label as string, started as integer)
    if started < 0 then return
    m.global.reefMotionTraceSink.callFunc("traceDetailSpan", label, started)
end sub
