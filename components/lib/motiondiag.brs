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
    if report.schema <> 1 then return false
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
