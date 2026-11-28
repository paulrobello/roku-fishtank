' Registry I/O is owned by the native main thread. The sampler hands it a
' completed JSON result via the message port, never by polling the render thread.
sub motionCaptureWatch(scene as object, port as object)
    try
        store = CreateObject("roRegistrySection", "ReefTankDiagnostics")
        if store.read("motionReportArm") <> "1" then return
        watchingStart = scene.observeField("motionCaptureStarted", port)
        watchingResult = scene.observeField("motionCaptureResult", port)
        if watchingStart and watchingResult then
            scene.motionCaptureRequested = true
        else
            print "MOTION_CAPTURE observer setup failed; left armed"
        end if
    catch e
        print "MOTION_CAPTURE setup failed; left armed"
    end try
end sub

sub motionCaptureEvent(msg as object)
    key = msg.getField()
    if key <> "motionCaptureStarted" and key <> "motionCaptureResult" then return
    result = ""

    if key = "motionCaptureResult" then
        result = msg.getData()
        if result = "" then return
        print "REEFTANK_MOTION_REPORT " + result
    end if
    try
        store = CreateObject("roRegistrySection", "ReefTankDiagnostics")
        if key = "motionCaptureStarted" then
            if msg.getData() <> true then return
            if not store.write("motionReportArm", "0") or not store.flush() then print "MOTION_CAPTURE could not clear arm flag"
        else
            saved = store.write("lastMotionReport", result)
            cleared = store.write("motionReportArm", "0")
            if not saved or not cleared or not store.flush() then print "MOTION_CAPTURE could not save locally"
        end if
    catch e
        print "MOTION_CAPTURE registry unavailable"
    end try
end sub
