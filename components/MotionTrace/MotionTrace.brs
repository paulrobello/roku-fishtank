sub init()
    m.clock = CreateObject("roTimespan")
    m.timing = motionTraceEmpty()
end sub

function traceNow() as integer
    return m.clock.totalMilliseconds()
end function

sub traceSpan(label as string, started as integer)
    finished = traceNow()
    motionTraceAddSpan(m.timing, label, started, finished)
end sub

sub traceHandoff(label as string, lateMs as integer)
    motionTraceAddHandoff(m.timing, label, lateMs)
end sub

function traceSample() as integer
    now = traceNow()
    motionTraceAddSample(m.timing, now)
    return now
end function

function traceResult() as object
    return motionTraceSummary(m.timing)
end function

sub traceDetailSpan(label as string, started as integer)
    finished = traceNow()
    motionTraceAddSpanTyped(m.timing, label, started, finished, true)
end sub
