' One-shot native motion report, invoked by the native asset-readiness gate.
' An arm flag installs the callback sampler. A normal run never creates one.

function motionReportDurationMs() as integer
    return 30000
end function

' Called by the native entry point after render-ready. Returns true only when
' this run consumed the arm flag and sampling is active.
function motionReportNativeReady() as boolean
    if m.motionReportActive = true then return true
    if not motionReportIsArmed() then return false
    ' Consume before sampling so a crash cannot cause repeated armed runs.
    if not motionReportDisarm() then return false
    m.motionReportActive = true
    m.motionReportTrace = CreateObject("roSGNode", "MotionTrace")
    m.global.addFields({ reefMotionTraceSink: m.motionReportTrace })
    m.motionReportLastMs = -1
    m.motionReportSummary = motionReportEmpty()
    m.motionReportOptions = {
        detail: m.startDensity
        fishSchool: m.tankPrefs.fishSchool
        fishPopulation: m.tankPrefs.fishPopulation
        fishMotion: m.tankPrefs.fishMotion
        nightMode: m.tankPrefs.nightMode
        isNight: m.top.isNight
        drift: m.top.drift
        digitalClock: m.top.digitalClockEnabled
        tankLife: m.tankLife
    }
    m.motionReportTimer = m.top.createChild("Timer")
    ' A tiny interpolator supplies a render-thread callback. It is detached at
    ' the end of the one-shot; this is a callback-interval proxy, not presented
    ' frame proof.
    m.motionReportTicker = m.top.createChild("Rectangle")
    m.motionReportTicker.id = "motionReportTicker"
    m.motionReportTicker.width = 1
    m.motionReportTicker.height = 1
    m.motionReportTicker.color = &h00000000
    m.motionReportTicker.observeField("opacity", "motionReportOnFrame")
    m.motionReportAnimation = m.top.createChild("Animation")
    m.motionReportAnimation.duration = 1.0
    m.motionReportAnimation.repeat = true
    m.motionReportAnimation.easeFunction = "linear"
    interp = m.motionReportAnimation.createChild("FloatFieldInterpolator")
    interp.fieldToInterp = ["motionReportTicker.opacity"]
    interp.key = [0.0, 1.0]
    interp.keyValue = [0.0, 1.0]
    m.motionReportAnimation.control = "start"
    m.motionReportTimer.duration = motionReportDurationMs() / 1000.0
    m.motionReportTimer.repeat = false
    m.motionReportTimer.observeField("fire", "motionReportStop")
    m.motionReportTimer.control = "start"
    return true
end function

sub motionReportOnFrame()
    if m.motionReportActive <> true then return
    nowMs = m.motionReportTrace.callFunc("traceSample")
    if m.motionReportLastMs >= 0 then motionReportAddInterval(m.motionReportSummary, nowMs - m.motionReportLastMs)
    m.motionReportLastMs = nowMs
end sub

sub motionReportStop()
    if m.motionReportActive <> true then return
    m.motionReportActive = false
    if m.motionReportTimer <> invalid then
        m.motionReportTimer.control = "stop"
        m.motionReportTimer.unobserveField("fire")
        m.top.removeChild(m.motionReportTimer)
        m.motionReportTimer = invalid
    end if
    m.motionReportSummary.durationMs = m.motionReportTrace.callFunc("traceNow")
    trace = m.motionReportTrace.callFunc("traceResult")
    m.global.removeField("reefMotionTraceSink")
    m.motionReportTrace = invalid
    if m.motionReportAnimation <> invalid then
        m.motionReportAnimation.control = "stop"
        m.top.removeChild(m.motionReportAnimation)
        m.motionReportAnimation = invalid
    end if
    if m.motionReportTicker <> invalid then
        m.motionReportTicker.unobserveField("opacity")
        m.top.removeChild(m.motionReportTicker)
        m.motionReportTicker = invalid
    end if
    device = createObject("roDeviceInfo")
    app = createObject("roAppInfo")
    options = m.motionReportOptions
    if options = invalid then options = {}
    report = { schema: 2, trace: trace, model: device.getModel(), os: "", build: app.getVersion(), options: options, durationMs: m.motionReportSummary.durationMs, intervals: m.motionReportSummary.intervals, longGaps: m.motionReportSummary.longGaps, maxIntervalMs: m.motionReportSummary.maxIntervalMs, p95IntervalMs: motionReportP95(m.motionReportSummary), buckets: m.motionReportSummary.buckets }
    try
        osVersion = device.getOSVersion()
        report.os = launchOsVersionText(osVersion)
    catch e
    end try
    store = motionReportStore()
    if store.write("lastMotionReport", formatJson(report)) then store.flush()
    m.motionReportSummary = invalid
    m.motionReportOptions = invalid
end sub
