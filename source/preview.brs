' Browser-preview entry point. brs-engine has no screensaver entry point, so this
' Main builds the same scene as RunScreenSaver and runs the same message loop.
' Preview-only: bsconfig.json excludes this file and it must never ship to a device.
'
' URL params arrive as deep-link strings in args (seed, time, speed, freeze, scene, species,
' density, night, debug) and are exposed to the scene as m.global.previewSeed/previewTime/
' previewSpeed/previewFreeze/previewSpecies/previewDensity/previewNight/previewDebug.
' ?scene=<ComponentName> picks the scene to create (default ReefTank).
' ?night=1 / ?night=0 force the ReefTank night mode (P3); ?time=HH:MM (or
' YYYY-MM-DDTHH:MM) sets its clock, so dusk can be frozen deterministically.
sub Main(args as object)
    params = previewParseArgs(args)
    print "PREVIEW_PARAMS scene="; params.scene; " seed="; params.seed; " time="; params.time; " speed="; params.speed; " freeze="; params.freeze; " species="; params.species; " density="; params.density; " night="; params.night

    screen = createObject("roSGScreen")
    port = createObject("roMessagePort")
    screen.setMessagePort(port)
    screen.getGlobalNode().addFields({
        previewSeed: params.seed,
        previewTime: params.time,
        previewSpeed: params.speed,
        previewFreeze: params.freeze,
        previewSpecies: params.species,
        previewDensity: params.density,
        previewNight: params.night
        previewDebug: params.debug
        previewClock: params.clock
        previewClockFormat: params.clockFormat
    })
    ' Browser-only fixtures, excluded from every device package.
    if params.scene = "ReefTankSettings" and args.launchReportFixture <> invalid then
        fixtureStore = createObject("roRegistrySection", "ReefTankDiagnostics")
        fixtureText = ""
        if args.launchReportFixture = "ready" then fixtureText = formatJson({ model: "3810X", os: "16.0.4 / 853", osVersion: { major: "16", minor: "0", revision: "4", build: "853" }, build: "0.2.0003 / diag3", elapsedMs: 1234, status: "render-ready" })
        if args.launchReportFixture = "malformed" then fixtureText = "{}"
        fixtureStore.write("lastLaunch", fixtureText)
        fixtureStore.flush()
    end if
    if params.scene = "ReefTankSettings" and args.motionReportFixture <> invalid then
        fixtureStore = createObject("roRegistrySection", "ReefTankDiagnostics")
        fixtureText = "{}"
        if args.motionReportFixture = "ready" or args.motionReportFixture = "timing" then
            options = { detail: "normal", fishSchool: "small", fishPopulation: "fewer", fishMotion: "gentle", nightMode: "auto", isNight: true, drift: true, digitalClock: false, tankLife: { fishSchool: true, smallSchool: true } }
            fixtureReport = { schema: 1, model: "3810X", os: "16.0.4 / 853", build: "0.2.0016", options: options, durationMs: 30004, intervals: 1763, longGaps: 4, maxIntervalMs: 89, p95IntervalMs: 20 }
            if args.motionReportFixture = "timing" then
                fixtureReport.schema = 2
                fixtureReport.trace = { gaps25: 12, gaps33: 4, cadence: 2, gapPairs: 3, spans: { "Fish update": { maxMs: 31, totalMs: 80, count: 220 } }, handoffs: { Fish: { count: 20, lateCount: 3, maxLateMs: 20 } }, examples: [{ at: 1200, gap: 89, label: "Fish update", overlap: 31 }] }
            end if
            fixtureText = formatJson(fixtureReport)
        end if
        fixtureStore.write("lastMotionReport", fixtureText)
        fixtureStore.flush()
    end if
    if args.lifeFixture <> invalid then
        lifeFixture = ParseJson(args.lifeFixture)
        if type(lifeFixture) = "roAssociativeArray" then
            store = CreateObject("roRegistrySection", "ReefTank")
            for each key in ["bubbles", "seaweed", "shrimp", "crab", "glow", "caustics", "godRays", "fishSchool", "layeredCoral", "archSwimmer", "anemone", "ripples", "starfish", "lionfish", "fishPopulation", "fishMotion"]
                if lifeFixture[key] <> invalid then store.write(key, lifeFixture[key])
            end for
            if lifeFixture.detailProfile <> invalid then store.write("detailProfile", lifeFixture.detailProfile)
            store.flush()
        end if
    end if
    motionCaptureProbe = params.scene = "ReefTank" and args.motionReportFixture = "record"
    if motionCaptureProbe then
        fixtureStore = createObject("roRegistrySection", "ReefTankDiagnostics")
        fixtureStore.write("motionReportArm", "1")
        fixtureStore.write("lastMotionReport", "")
        fixtureStore.flush()
        screen.getGlobalNode().addFields({ reefNativeStartup: true })
    end if
    scene = screen.createScene(params.scene)
    screen.show()
    if motionCaptureProbe then
        motionCaptureWatch(scene, port)
        scene.launchWatch = true
    end if
    if args.detailProbe = "1" and params.scene = "ReefTank" then
        counts = { fish: 0, schools: 0, seaweed: 0, emission: 0 }
        previewCountDetail(scene, counts)
        print "PREVIEW_DETAIL " + FormatJson(counts)
    end if
    if args.lifeProbe = "1" and params.scene = "ReefTank" then
        ' brs-engine lowercases an AA key once a member assignment touches it, so a counter the
        ' tests compare is spelled lowercase here and keeps one name whether or not it was counted.
        counts = { fish: 0, schools: 0, seaweed: 0, emission: 0, bubbles: 0, shrimp: 0, crab: 0, caustics: 0, dayrays: 0, moonrays: 0, layeredcoral: 0, archswimmer: 0, anemone: 0, anemoneBodyWithTentacles: false, anemoneCrownOverRoots: false, anemoneTentacles: 0, anemoneAheadOfFish: false, ripples: 0, starfish: 0, lionfish: 0, backdropglow: 0, othercoralglow: 0 }
        previewCountDetail(scene, counts)
        print "PREVIEW_LIFE " + FormatJson(counts)
    end if
    if args.locale <> invalid and params.scene = "ReefTankSettings" then
        print "PREVIEW_LOCALE "; CreateObject("roDeviceInfo").GetCurrentLocale()
        print "PREVIEW_SUBTITLE "; scene.findNode("subtitle").text
        print "PREVIEW_HINT "; scene.findNode("hint").text
        for each row in scene.findNode("options").content.getChildren(-1, 0)
            print "PREVIEW_OPTION "; row.title
        end for
    end if

    timeout = 0
    if params.freeze > 0 then timeout = 50
    probeUntil = 0
    nextProbe = 0
    if args.driftProbe = "1" and params.scene = "ReefTank" then
        timeout = 50
        probeUntil = 18000
        anim = scene.findNode("camera").findNode("cameraDrift")
        print "PREVIEW_DRIFT_SETUP " + FormatJson({ duration: anim.duration, running: anim.state = "running" })
    end if
    clock = createObject("roTimespan")
    clockProbe = args.clockProbe = "1" and params.scene = "ReefTank"
    if clockProbe then timeout = 100
    nextClockProbe = 0
    lifeMenuProbe = args.lifeProbe = "1" and params.scene = "ReefTankSettings"
    if lifeMenuProbe or motionCaptureProbe then timeout = 100
    priorMotionProbe = ""
    priorLifeMenu = ""
    frozen = false
    previousDialogTitle = ""
    while true
        msg = wait(timeout, port)
        if motionCaptureProbe then
            if type(msg) = "roSGNodeEvent" then motionCaptureEvent(msg)
            rawReport = fixtureStore.read("lastMotionReport")
            report = invalid
            if rawReport <> "" then report = ParseJson(rawReport)
            state = FormatJson({ launch: scene.launchOutcome, report: report, armed: fixtureStore.read("motionReportArm") = "1", sampling: scene.findNode("motionReportTicker") <> invalid })
            if state <> priorMotionProbe then
                print "PREVIEW_MOTION_CAPTURE " + state
                priorMotionProbe = state
            end if
        end if
        if lifeMenuProbe then
            places = scene.findNode("places")
            options = scene.findNode("options")
            data = { menu: places.visible, focus: options.itemFocused, rows: [], hint: scene.findNode("hint").text }
            list = options
            if places.visible then
                list = places
                data.focus = places.itemFocused
            end if
            for each row in list.content.getChildren(-1, 0)
                data.rows.push(row.title)
            end for
            if scene.dialog <> invalid and scene.dialog.isSubtype("StandardMessageDialog") and not scene.dialog.wasClosed then
                data.dialog = scene.dialog.title
                data.buttons = scene.dialog.buttons
                data.messages = scene.dialog.message
            end if
            status = FormatJson(data)
            if status <> priorLifeMenu then
                print "PREVIEW_LIFE_MENU " + status
                priorLifeMenu = status
            end if
        end if
        if args.locale <> invalid and params.scene = "ReefTankSettings" then
            currentDialogTitle = ""
            if scene.dialog <> invalid then currentDialogTitle = scene.dialog.title
            if currentDialogTitle <> previousDialogTitle then
                print "PREVIEW_DIALOG "; currentDialogTitle
                previousDialogTitle = currentDialogTitle
            end if
        end if
        if type(msg) = "roSGScreenEvent" and msg.isScreenClosed() then exit while
        if clockProbe and clock.totalMilliseconds() >= nextClockProbe then
            clockNode = scene.findNode("backgroundClock")
            if clockNode <> invalid then
                anim = clockNode.findNode("clockShimmer")
                data = { visible: clockNode.visible, created: anim <> invalid, scale: clockNode.findNode("clockFace").scale }
                print "PREVIEW_CLOCK_SHIMMER " + FormatJson(data)
            end if
            nextClockProbe += 300
            if nextClockProbe > 5400 then
                clockProbe = false
                if params.freeze = 0 then timeout = 0
            end if
        end if
        if probeUntil > 0 and clock.totalMilliseconds() >= nextProbe then
            camera = scene.findNode("camera")
            if camera <> invalid then
                print "PREVIEW_DRIFT " + FormatJson([camera.findNode("waterGradient").translation[0], camera.findNode("midCoral").translation[0], camera.findNode("foreground").translation[0]])
            end if
            nextProbe = nextProbe + 150
            if nextProbe > probeUntil then
                probeUntil = 0
                if params.freeze = 0 then timeout = 0
            end if
        end if
        if params.freeze > 0 then
            if frozen
                ' Animations started after the freeze are paused too, so the frame stays stable.
                previewFreezeTree(scene, scene, -1)
            else if clock.totalMilliseconds() >= params.freeze * 1000
                previewFreezeTree(scene, scene, params.freeze)
                frozen = true
                timeout = 250
                print "PREVIEW_FROZEN t="; params.freeze
            end if
        end if
    end while
end sub

function previewParseArgs(args as object) as object
    params = { scene: "ReefTank", seed: 0, time: "", speed: 1.0, freeze: 0.0, species: "", density: "", night: "", debug: 0, clock: "", clockFormat: "" }
    if args = invalid then return params
    if args.scene <> invalid and args.scene <> "" then params.scene = args.scene
    if args.seed <> invalid then params.seed = args.seed.toInt()
    if args.time <> invalid then params.time = args.time
    if args.speed <> invalid then params.speed = val(lCase(args.speed).replace("x", ""))
    if args.freeze <> invalid then params.freeze = val(args.freeze)
    if args.species <> invalid then params.species = args.species
    if args.density = "calm" then params.density = "normal"
    if args.density = "normal" or args.density = "busy" then params.density = "high"
    if args.density = "potato" or args.density = "low" or args.density = "high" then params.density = args.density
    if args.potato = "1" then params.density = "potato"
    if args.detail <> invalid then params.density = args.detail
    if args.night <> invalid then params.night = args.night
    if args.debug <> invalid then params.debug = args.debug.toInt()
    if args.clock <> invalid then params.clock = args.clock
    if args.clockFormat <> invalid then params.clockFormat = args.clockFormat
    return params
end function

' Pauses every running Animation under node. When t >= 0 it also snaps each paused
' Animation's targets to their value at t seconds after scene start, so reloads freeze
' on an identical frame regardless of when the pause lands. Assumes the animation
' started with the scene (true for animations started in init()).
sub previewFreezeTree(node as object, scene as object, t as float)
    if node.subtype() = "Animation" and node.state = "running" then
        node.control = "pause"
        if t >= 0 then previewSeekAnimation(node, scene, t)
    end if
    for i = 0 to node.getChildCount() - 1
        previewFreezeTree(node.getChild(i), scene, t)
    end for
end sub

sub previewSeekAnimation(anim as object, scene as object, t as float)
    duration = anim.duration
    if duration <= 0 then return
    delay = anim.delay
    if anim.repeat then
        period = duration + delay
        elapsed = t - int(t / period) * period - delay
    else
        elapsed = t - delay
    end if
    f = elapsed / duration
    if f < 0 then f = 0
    if f > 1 then f = 1
    f = previewEase(f, anim.easeFunction)
    for i = 0 to anim.getChildCount() - 1
        previewApplyInterpolator(anim.getChild(i), f, scene)
    end for
end sub

' Mirrors the brs-scenegraph ease curves (default outCubic).
function previewEase(f as float, name as string) as float
    n = lCase(name)
    if n = "" then n = "outcubic"
    if n = "linear" then return f
    if n = "inquad" then return f * f
    if n = "outquad" then return f * (2 - f)
    if n = "inoutquad" then
        if f < 0.5 then return 2 * f * f
        return (4 - 2 * f) * f - 1
    end if
    if n = "incubic" then return f * f * f
    if n = "outcubic" then return (f - 1) * (f - 1) * (f - 1) + 1
    if n = "inoutcubic" then
        if f < 0.5 then return 4 * f * f * f
        return 4 * (f - 1) * (f - 1) * (f - 1) + 1
    end if
    print "PREVIEW_WARN freeze: ease "; name; " not mirrored, using linear"
    return f
end function

sub previewApplyInterpolator(interp as object, f as float, scene as object)
    target = interp.fieldToInterp
    if type(target) = "roArray" then target = target[0]
    if target = invalid or target = "" then return
    parts = target.split(".")
    if parts.count() <> 2 then return
    node = scene.findNode(parts[0])
    keys = interp.key
    values = interp.keyValue
    if node = invalid or keys = invalid or values = invalid or keys.count() = 0 then return
    if interp.reverse then f = 1 - f

    last = keys.count() - 1
    if last > values.count() - 1 then last = values.count() - 1
    if last = 0 or f <= keys[0] then
        node.setField(parts[1], values[0])
        return
    end if
    if f >= keys[last] then
        node.setField(parts[1], values[last])
        return
    end if
    i = 0
    while i < last - 1 and f > keys[i + 1]
        i = i + 1
    end while
    span = keys[i + 1] - keys[i]
    u = 0.0
    if span > 0 then u = (f - keys[i]) / span
    a = values[i]
    b = values[i + 1]

    kind = interp.subtype()
    if kind = "Vector2DFieldInterpolator" then
        node.setField(parts[1], [a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u])
    else if kind = "ColorFieldInterpolator" then
        node.setField(parts[1], previewLerpColorHsv(a, b, u))
    else
        node.setField(parts[1], a + (b - a) * u)
    end if
end sub

' Preview-only inspection of allocated nodes, including initially hidden ones.
sub previewCountDetail(node as object, counts as object)
    kind = node.subtype()
    if kind = "Fish" then
        counts.fish += 1
        if counts.doesExist("lionfish") and node.species = "lionfish" then counts.lionfish += 1
    end if
    if kind = "School" then counts.schools += 1
    if kind = "Seaweed" then counts.seaweed += 1
    if counts.doesExist("bubbles") then
        if kind = "Bubbles" then
            for j = 0 to node.getChildCount() - 1
                if node.getChild(j).subtype() = "Poster" then counts.bubbles += 1
            end for
        end if
        id = LCase(node.id)
        if Instr(1, id, "_shrimplane") > 0 then counts.shrimp += 1
        if Instr(1, id, "_crablane") > 0 then counts.crab += 1
        if Instr(1, id, "_caustics") > 0 and Instr(1, id, "_causticscroll") = 0 then counts.caustics += 1
        if kind = "ArchSwimmer" then counts.archSwimmer += 1
        ' reefAnemoneFront is the id components/lib/layerorder.brs inserts fish before.
        if kind = "Group" and id = "reefanemonefront" then
            counts.anemone += 1
            if node.getChildCount() > 0 then
                body = node.getChild(node.getChildCount() - 1)
                counts.anemoneCrownOverRoots = body.subtype() = "Poster" and Instr(1, LCase(body.uri), "/anemone_body.") > 0
            end if
            for j = 0 to node.getChildCount() - 1
                child = node.getChild(j)
                if child.subtype() = "Group" then counts.anemoneTentacles += 1
                if child.subtype() = "Poster" and Instr(1, LCase(child.uri), "/anemone_body.") > 0 then counts.anemoneBodyWithTentacles = true
            end for
            lane = node.getParent()
            for j = 0 to lane.getChildCount() - 1
                sibling = lane.getChild(j)
                if sibling.isSameNode(node) then exit for
                if sibling.subtype() = "FishBrain" then counts.anemoneAheadOfFish = true
            end for
        end if
        if kind = "Group" and Instr(1, id, "_ripplescroll") > 0 then counts.ripples += 1
        if Instr(1, id, "_starfish") > 0 then counts.starfish += 1
        if kind = "Poster" then
            if Left(id, 10) = "mid_coral_" or Left(id, 12) = "front_coral_" then counts.layeredCoral += 1
            if id = "nightglow_glow_backdrop_1" then counts.backdropglow += 1
            if Left(id, 9) = "nightglow" and id <> "nightglow_glow_backdrop_1" then counts.othercoralglow += 1
            if Left(id, 16) = "nightdayshaftray" then counts.dayrays += 1
            if Left(id, 17) = "nightmoonshaftray" then counts.moonrays += 1
        end if
    end if
    if kind = "Poster" then
        id = LCase(node.id)
        uri = LCase(node.uri)
        if Left(id, 9) = "nightglow" or Left(id, 12) = "nightsparkle" or Instr(1, id, "_organ") > 0 or Instr(1, uri, "glow") > 0 then counts.emission += 1
    end if
    for i = 0 to node.getChildCount() - 1
        previewCountDetail(node.getChild(i), counts)
    end for
end sub
