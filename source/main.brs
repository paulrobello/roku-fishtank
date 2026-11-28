sub RunScreenSaver()
    launchClock = createObject("roTimespan")
    reefRunScreen("ReefTank", launchClock)
end sub

' Settings saves changes immediately; memory-pressure exit never rewrites them.
sub RunScreenSaverSettings()
    reefRunScreen("ReefTankSettings")
end sub

sub reefRunScreen(sceneName as string, launchClock = invalid as dynamic)
    if launchClock <> invalid then launchRecord("started", launchClock.totalMilliseconds())
    screen = createObject("roSGScreen")
    port = createObject("roMessagePort")
    screen.setMessagePort(port)
    memory = memoryMonitorCreate(port)
    ' Avoid allocating a scene if the app is already under critical pressure.
    if launchClock <> invalid then
        screen.getGlobalNode().addFields({ reefNativeStartup: true })
    end if
    if memoryMonitorStartup(memory, screen) then
        if launchClock <> invalid then launchRecord("memory-pressure", launchClock.totalMilliseconds())
        memoryMonitorStop(memory)
        return
    end if
    scene = screen.createScene(sceneName)
    if scene = invalid then
        if launchClock <> invalid then launchRecord("asset-error", launchClock.totalMilliseconds())
        screen.close()
        memoryMonitorStop(memory)
        return
    end if
    screen.show()
    launchPending = launchClock <> invalid
    waitMs = 0
    if launchPending then
        motionCaptureWatch(scene, port)
        observed = scene.observeField("launchOutcome", port)
        print "LAUNCH observer="; observed
        waitMs = 100
        scene.launchWatch = true
    end if
    while true
        msg = wait(waitMs, port)
        outcome = ""
        if type(msg) = "roSGScreenEvent" then
            if msg.isScreenClosed() then exit while
        else if type(msg) = "roSGNodeEvent" then
            motionCaptureEvent(msg)
            if launchPending and msg.getField() = "launchOutcome" then outcome = launchTerminalOutcome(msg.getData())
        else if memoryMonitorHandle(memory, msg, screen) then
            if launchClock <> invalid then launchRecord("memory-pressure", launchClock.totalMilliseconds())
            exit while
        end if
        if launchPending then
            ' No synchronous render-thread readback: this timeout must still
            ' expire if the render thread cannot answer a rendezvous.
            if outcome <> "" then
                launchRecord(outcome, launchClock.totalMilliseconds())
                launchPending = false
            else if launchClock.totalMilliseconds() >= 65000 then
                launchRecord("timeout", launchClock.totalMilliseconds())
                launchPending = false
            end if
            if not launchPending then waitMs = 0
        end if
    end while
    memoryMonitorStop(memory)
end sub
