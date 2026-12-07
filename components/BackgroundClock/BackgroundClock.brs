sub init()
    m.ready = false
    m.shimmer = invalid
    m.label = m.top.findNode("backgroundClockText")
    m.label.font.size = 156
    m.period = m.top.findNode("backgroundClockPeriod")
    m.period.font.size = 54
    m.face = m.top.findNode("clockFace")
    m.tick = m.top.findNode("clockTick")
    m.tick.observeField("fire", "clockRefresh")
    m.drift = m.top.findNode("clockDrift")
    interp = m.top.findNode("clockDriftInterp")
    plan = clockDriftPlan()
    interp.key = plan.keys
    interp.keyValue = plan.values
    m.drift.duration = plan.duration
    m.device = CreateObject("roDeviceInfo")
    m.freeze = 0.0
    if m.global.hasField("previewFreeze") then m.freeze = m.global.previewFreeze
    m.fixedMinutes = invalid
    if m.global.hasField("previewTime") then m.fixedMinutes = clockPreviewMinutes(m.global.previewTime)
    if m.freeze > 0 and m.fixedMinutes = invalid then m.fixedMinutes = 720
    m.scene = invalid
    m.ready = true
    onClockEnabled()
end sub

' Called after attachment; do not depend on getScene() being ready during init.
sub clockStart(scene as object)
    m.scene = scene
    m.scene.observeField("nightBlend", "onClockLight")
    m.scene.observeField("clockFormat", "onClockFormat")
    clockRefreshLight()
end sub

sub onClockEnabled()
    if m.ready <> true then return
    m.top.visible = m.top.enabled
    m.tick.control = "stop"
    m.drift.control = "stop"
    onClockShimmer()
    if not m.top.enabled then return
    clockRefresh()
    if m.freeze > 0 then
        m.face.translation = clockDriftAt(m.freeze)
    else
        m.drift.control = "start"
        m.tick.control = "start"
    end if
end sub

' One native scale interpolation on the existing clock face, with no extra
' labels, shaders, timer callbacks, or text updates. Idle until explicitly enabled.
sub onClockShimmer()
    if m.ready <> true then return
    if not m.top.enabled or not m.top.shimmer then
        if m.shimmer <> invalid then m.shimmer.control = "stop"
        m.face.scale = [1.1, 1.1]
        m.face.scaleRotateCenter = [0, 0]
        return
    end if
    m.face.scaleRotateCenter = [321, 100]
    if m.freeze > 0 then
        m.face.scale = clockShimmerScale(m.freeze / clockShimmerDuration())
        return
    end if
    if m.shimmer = invalid then
        plan = clockShimmerPlan()
        m.shimmer = m.top.createChild("Animation")
        m.shimmer.id = "clockShimmer"
        m.shimmer.repeat = true
        m.shimmer.easeFunction = "linear"
        m.shimmer.duration = plan.duration
        interp = m.shimmer.createChild("Vector2DFieldInterpolator")
        interp.fieldToInterp = ["clockFace.scale"]
        interp.key = plan.keys
        interp.keyValue = plan.values
    end if
    m.shimmer.control = "start"
end sub

sub onClockFormat()
    if m.ready = true then clockRefresh()
end sub

sub onClockLight()
    if m.ready = true then clockRefreshLight()
end sub

sub clockRefreshLight()
    blend = 0.0
    if m.scene <> invalid and m.scene.hasField("nightBlend") then blend = m.scene.nightBlend
    m.top.opacity = clockOpacity(blend)
    color = clockColor(blend)
    m.label.color = color
    m.period.color = color
end sub

sub clockRefresh()
    started = motionTraceBegin()
    clockRefreshTraced()
    motionTraceEnd("Clock refresh", started)
end sub

sub clockRefreshTraced()
    if not m.top.enabled then return
    format = m.device.GetClockFormat()
    minutes = m.fixedMinutes
    if minutes = invalid then
        now = CreateObject("roDateTime")
        now.ToLocalTime()
        minutes = now.GetHours() * 60 + now.GetMinutes()
    end if
    if m.freeze > 0 then format = "12h"
    preference = "device"
    if m.scene <> invalid then preference = m.scene.clockFormat
    format = clockResolveFormat(preference, format)
    parts = clockParts(minutes, format)
    if m.label.text <> parts.time then m.label.text = parts.time
    periodText = ""
    if parts.period = "AM" then periodText = tr("AM")
    if parts.period = "PM" then periodText = tr("PM")
    if m.period.text <> periodText then m.period.text = periodText
    m.period.visible = parts.period <> ""
    ' Right alignment keeps a consistent 12px gap for both 1:05 and 11:05.
    if parts.period = "" then
        m.label.width = 642
        m.label.horizAlign = "center"
    else
        m.label.width = 500
        m.label.horizAlign = "right"
    end if
    clockRefreshLight()
end sub
