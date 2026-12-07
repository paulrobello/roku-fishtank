' Opt-in, local-only motion report helpers. No frame data is retained: intervals are
' accumulated into fixed buckets so a run has bounded memory and no per-frame I/O.

function motionReportStore() as object
    return createObject("roRegistrySection", "ReefTankDiagnostics")
end function

function motionReportArmNextRun() as boolean
    store = motionReportStore()
    ok = store.write("motionReportArm", "1")
    if ok then ok = store.flush()
    return ok
end function

function motionReportDisarm() as boolean
    store = motionReportStore()
    ok = store.write("motionReportArm", "0")
    if ok then ok = store.flush()
    return ok
end function

function motionReportIsArmed() as boolean
    return motionReportStore().read("motionReportArm") = "1"
end function

function motionReportRead() as dynamic
    raw = motionReportStore().read("lastMotionReport")
    if raw = invalid or raw = "" then return invalid
    try
        report = parseJson(raw)
        if motionReportValid(report) then return report
    catch e
    end try
    return invalid
end function

function motionReportBuckets() as object
    return [10, 14, 16, 20, 25, 33, 50, 100, 250]
end function

function motionReportEmpty() as object
    return { limits: motionReportBuckets(), intervals: 0, longGaps: 0, maxIntervalMs: 0, durationMs: 0, buckets: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] }
end function

function motionReportBucketIndex(intervalMs as integer, limits as object) as integer
    for i = 0 to limits.count() - 1
        if intervalMs <= limits[i] then return i
    end for
    return limits.count()
end function

sub motionReportAddInterval(summary as object, intervalMs as integer)
    if intervalMs <= 0 then return
    summary.intervals += 1
    index = motionReportBucketIndex(intervalMs, summary.limits)
    summary.buckets[index] += 1
    if intervalMs >= 50 then summary.longGaps += 1
    if intervalMs > summary.maxIntervalMs then summary.maxIntervalMs = intervalMs
end sub

function motionReportP95(summary as object) as integer
    if summary.intervals <= 0 then return 0
    target = int((summary.intervals * 95 + 99) / 100)
    seen = 0
    limits = summary.limits
    for i = 0 to summary.buckets.count() - 1
        seen = seen + summary.buckets[i]
        if seen >= target then
            if i < limits.count() and limits[i] < summary.maxIntervalMs then return limits[i]
            return summary.maxIntervalMs
        end if
    end for
    return summary.maxIntervalMs
end function

function motionReportValid(report as dynamic) as boolean
    if type(report) <> "roAssociativeArray" then return false
    if report.schema <> 1 and report.schema <> 2 then return false
    if report.schema = 2 and type(report.trace) <> "roAssociativeArray" then return false
    for each key in ["model", "os", "build"]
        if type(report[key]) <> "String" and type(report[key]) <> "roString" then return false
    end for
    for each key in ["durationMs", "intervals", "longGaps", "maxIntervalMs", "p95IntervalMs"]
        if type(report[key]) <> "Integer" and type(report[key]) <> "roInt" then return false
        if report[key] < 0 then return false
    end for
    if type(report.options) <> "roAssociativeArray" then return false
    if type(report.options.tankLife) <> "roAssociativeArray" then return false
    for each key in ["detail", "fishSchool", "fishPopulation", "fishMotion", "nightMode"]
        value = report.options[key]
        if type(value) <> "String" and type(value) <> "roString" then return false
    end for
    return report.longGaps <= report.intervals and report.p95IntervalMs <= report.maxIntervalMs
end function

function motionTraceEmpty() as object
    return { last: -1, priorGap: -1, gaps25: 0, gaps33: 0, cadence: 0, gapPairs: 0, spans: {}, handoffs: {}, recent: [], cursor: 0, examples: [], gapTimes: [], microGaps: [], schoolEdges: [], unmatched: 0 }
end function

sub motionTraceAddSpan(s as object, label as string, started as integer, finished as integer)
    motionTraceAddSpanTyped(s, label, started, finished, false)
end sub

sub motionTraceAddSpanTyped(s as object, label as string, started as integer, finished as integer, detail as boolean)
    ms = finished - started
    row = s.spans[label]
    if row = invalid then
        row = { count: 0, totalMs: 0, maxMs: 0 }
        s.spans[label] = row
    end if
    row.count += 1
    if label = "School handoff" and s.schoolEdges.count() < 64 then s.schoolEdges.push([started, finished])
    row.totalMs += ms
    if ms > row.maxMs then row.maxMs = ms
    if ms < 2 then return
    span = { label: label, started: started, finished: finished, detail: detail }
    if s.recent.count() < 48 then
        s.recent.push(span)
    else
        s.recent[s.cursor] = span
        s.cursor = (s.cursor + 1) mod 48
    end if
end sub

sub motionTraceAddHandoff(s as object, label as string, lateMs as integer)
    row = s.handoffs[label]
    if row = invalid then
        row = { count: 0, lateCount: 0, maxLateMs: 0 }
        s.handoffs[label] = row
    end if
    row.count += 1
    if lateMs >= 16 then row.lateCount += 1
    if lateMs > row.maxLateMs then row.maxLateMs = lateMs
end sub

sub motionTraceAddSample(s as object, now as integer)
    last = s.last
    if now <= last then return
    s.last = now
    elapsed = now - last
    if last < 0 or elapsed < 25 then return
    s.gaps25 += 1
    ' Preserve enough micro-gap timestamps for phase comparison without unbounded growth.
    if s.microGaps.count() < 240 then s.microGaps.push([now, elapsed])
    if elapsed < 34 then return
    s.gaps33 += 1
    if s.priorGap >= 0 then
        s.gapPairs += 1
        separation = now - s.priorGap
        if separation >= 750 and separation <= 2250 then s.cadence += 1
    end if
    s.priorGap = now
    if s.gapTimes.count() < 64 then s.gapTimes.push([now, elapsed])
    best = { at: now, gap: elapsed, label: "", overlap: 0, detail: "", detailMs: 0 }
    for each span in s.recent
        fromMs = span.started
        toMs = span.finished
        if last > fromMs then fromMs = last
        if now < toMs then toMs = now
        overlap = toMs - fromMs
        if overlap > best.overlap then
            best.label = span.label
            best.overlap = overlap
        end if
        if span.detail and overlap > best.detailMs then
            best.detail = span.label
            best.detailMs = overlap
        end if
    end for
    if best.overlap = 0 then s.unmatched += 1
    if s.examples.count() < 8 then
        s.examples.push(best)
    else
        smallest = 0
        for i = 1 to s.examples.count() - 1
            if s.examples[i].gap < s.examples[smallest].gap then smallest = i
        end for
        if best.gap > s.examples[smallest].gap then s.examples[smallest] = best
    end if
end sub

function motionTraceSummary(s as object) as object
    return { gaps25: s.gaps25, gaps33: s.gaps33, cadence: s.cadence, gapPairs: s.gapPairs, spans: s.spans, handoffs: s.handoffs, examples: s.examples, gapTimes: s.gapTimes, microGaps: s.microGaps, schoolEdges: s.schoolEdges, unmatched: s.unmatched }
end function
