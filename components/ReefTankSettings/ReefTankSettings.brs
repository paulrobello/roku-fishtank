' Layout is authored at 1920x1080 and the panel Group is scaled to the UI resolution.
sub init()
    PANEL_W = 1100
    PANEL_H = 760
    m.rowH = 52
    m.rowsY = 200
    dr = m.top.currentDesignResolution
    s = dr.width / 1920.0

    backdrop = m.top.findNode("backdrop")
    backdrop.width = 2546 * s
    backdrop.height = 1080 * s
    if not m.global.hasField("previewSpeed") then
        backdrop.loadDisplayMode = "limitSize"
        backdrop.loadWidth = dr.width
        backdrop.loadHeight = dr.height
    end if
    backdrop.uri = "pkg:/images/decor/reef_backdrop.webp"
    backdrop.translation = [-313 * s, 0]
    shade = m.top.findNode("dim")
    shade.width = dr.width
    shade.height = dr.height

    panel = m.top.findNode("panel")
    panel.scale = [s, s]
    panel.translation = [(dr.width - PANEL_W * s) / 2, (dr.height - PANEL_H * s) / 2]
    m.top.findNode("panelBg").width = PANEL_W
    m.top.findNode("panelBg").height = PANEL_H
    edge = m.top.findNode("panelEdge")
    edge.width = PANEL_W
    edge.height = 4
    edge.translation = [0, 0]

    titleFont = "font:LargeBoldSystemFont"
    bodyFont = "font:MediumBoldSystemFont"
    smallFont = "font:SmallestSystemFont"
    m.top.findNode("subtitle").text = tr("Screensaver settings")
    m.top.findNode("hint").text = tr("OK changes a value. Up / down moves. Back saves and exits.")
    settingsUiPlace(m.top.findNode("title"), titleFont, 60, 36, PANEL_W - 120, 90)
    settingsUiPlace(m.top.findNode("subtitle"), smallFont, 60, 110, PANEL_W - 120, 64)
    settingsUiPlace(m.top.findNode("hint"), smallFont, 60, PANEL_H - 82, PANEL_W - 120, 64)

    m.keys = ["nightMode", "density", "tankLife", "drift", "solarLocation", "digitalClock", "clockShimmer", "clockFormat", "changelog", "launchReport", "motionReport"]
    m.titles = { nightMode: tr("Night mode"), density: tr("Detail"), drift: tr("Camera drift"), digitalClock: tr("Background clock"), clockFormat: tr("Clock format"), clockShimmer: tr("Clock shimmer") }
    m.shown = {
        nightMode: { auto: tr("Auto"), day: tr("Always day"), night: tr("Always night") }
        density: { potato: tr("Potato"), low: tr("Low"), normal: tr("Normal"), high: tr("High") }
        drift: { off: tr("Off"), slow: tr("Slow"), medium: tr("Medium"), fast: tr("Fast") }
        digitalClock: { on: tr("On"), off: tr("Off") }
        clockShimmer: { on: tr("On"), off: tr("Off") }
        clockFormat: { device: tr("Device setting"), "12h": tr("12-hour"), "24h": tr("24-hour") }
    }
    m.lifeGroups = [
        { title: tr("Fish"), keys: ["fishPopulation", "fishMotion", "fishTurning", "fishSchool", "archSwimmer", "lionfish"] }
        { title: tr("Critters"), keys: ["shrimp", "crab", "anemone", "starfish"] }
        { title: tr("Plants & coral"), keys: ["seaweed", "layeredCoral"] }
        { title: tr("Water & lighting"), keys: ["bubbles", "glow", "caustics", "godRays"] }
    ]
    m.lifeTitles = {
        bubbles: tr("Bubbles"), seaweed: tr("Seaweed"), shrimp: tr("Shrimp"), crab: tr("Crab")
        glow: tr("Glow"), caustics: tr("Caustics"), godRays: tr("God rays")
        fishSchool: tr("Fish school"), layeredCoral: tr("Layered coral"), archSwimmer: tr("Arch swimmer")
        anemone: tr("Anemone"), starfish: tr("Starfish"), lionfish: tr("Lionfish")
        fishPopulation: tr("Fish population"), fishMotion: tr("Fish motion"), fishTurning: tr("Fish turning")
    }
    m.lifeHints = {
        fishMotion: tr("Gentle: softer bursts and slower turns.")
        fishTurning: tr("Off: every fish swims one way across the tank and turns around only off screen.")
        fishSchool: tr("A small group of fish that swim together. Small keeps about half as many.")
        archSwimmer: tr("A small, dim fish that now and then swims through the little rock arch in the backdrop.")
        anemone: tr("The anemone where clownfish nestle. It needs Layered coral to be on.")
        layeredCoral: tr("Extra swaying coral and scenery layers in front of the painted backdrop.")
        glow: tr("Glowing coral, sparkles and flashlight fish at night.")
        caustics: tr("Moving ripples of light on the sand.")
        godRays: tr("Shafts of sunlight by day and moonlight by night.")
    }
    m.lifeShown = { auto: tr("Auto"), on: tr("On"), off: tr("Off"), small: tr("Small"), fewer: tr("Fewer"), gentle: tr("Gentle") }
    m.store = settingsRegistryStore()
    m.values = settingsLoad(m.store)
    m.location = settingsLocationLoad(m.store)

    ' Native list navigation handles Up/Down and OK in the separate settings context.
    ' No custom key handler is included in the screensaver package.
    m.options = m.top.findNode("options")
    m.options.translation = [60, m.rowsY]
    m.options.itemSize = [PANEL_W - 120, m.rowH]
    m.options.itemSpacing = [0, 0]
    m.options.numRows = 9
    m.options.font = bodyFont
    m.options.focusedFont = bodyFont
    content = createObject("roSGNode", "ContentNode")
    for each key in m.keys
        content.createChild("ContentNode")
    end for
    m.options.content = content
    settingsUiRefresh()
    m.options.observeField("itemSelected", "settingsUiSelected")
    m.options.setFocus(true)
    m.places = m.top.findNode("places")
    m.places.observeField("itemSelected", "settingsUiPlaceSelected")
    m.places.observeField("itemFocused", "settingsUiPlaceFocused")
end sub

sub settingsUiPlace(label as object, font as string, x as integer, y as integer, w as integer, h as integer)
    label.font = font
    label.translation = [x, y]
    label.width = w
    label.height = h
    label.vertAlign = "center"
end sub

' Update native list labels without replacing its content or moving focus.
sub settingsUiRefresh()
    for i = 0 to m.keys.count() - 1
        key = m.keys[i]
        if key = "solarLocation" then
            m.options.content.getChild(i).title = tr("Solar location: %1").replace("%1", settingsLocationLabel(m.location))
        else if key = "changelog" then
            m.options.content.getChild(i).title = tr("Changelog")
        else if key = "launchReport" then
            m.options.content.getChild(i).title = tr("Launch report")
        else if key = "motionReport" then
            m.options.content.getChild(i).title = tr("Motion Report")
        else if key = "tankLife" then
            m.options.content.getChild(i).title = tr("Tank Life")
        else
            value = m.values[key]
            if key = "drift" then value = settingsDriftChoice(m.values)
            m.options.content.getChild(i).title = tr("%1: %2").replace("%1", m.titles[key]).replace("%2", m.shown[key][value])
        end if
    end for
end sub

sub settingsUiSelected()
    row = m.options.itemSelected
    if row < 0 or row >= m.keys.count() then return
    key = m.keys[row]
    if key = "solarLocation" then
        settingsUiLocation()
        return
    end if
    if key = "launchReport" then
        settingsUiLaunchReport()
        return
    end if
    if key = "motionReport" then
        settingsUiMotionReport()
        return
    end if
    if key = "tankLife" then
        settingsUiTankLife()
        return
    end if
    if key = "changelog" then
        m.changelogEntries = ParseJson(ReadAsciiFile("pkg:/config/changelog.json"))
        if m.changelogEntries = invalid then return
        if m.changelogEntries.count() = 0 then return
        m.changelogIndex = 0
        settingsUiChangelog()
        return
    end if
    if key = "drift" then
        settingsCycleDrift(m.values)
    else
        m.values[key] = settingsStep(key, m.values[key], 1)
    end if
    settingsSave(m.store, m.values)
    settingsUiRefresh()
end sub

sub settingsUiTankLife(focusRow = 0 as integer)
    m.placeMode = "tankLifeGroups"
    names = []
    for each group in m.lifeGroups
        names.push(group.title)
    end for
    names.push(tr("Back to settings"))
    settingsUiShowPlaces(names, tr("Tank Life"), focusRow)
    m.top.findNode("hint").text = tr("Mix fish and critters. Open each category to choose what goes in your tank.")
end sub

sub settingsUiTankLifeGroup(selected as integer)
    if selected = m.lifeGroups.count() then
        settingsUiEndPlaces()
        return
    end if
    if selected > m.lifeGroups.count() then return
    m.placeMode = "tankLifeOptions"
    m.lifeGroupIndex = selected
    group = m.lifeGroups[selected]
    names = []
    for each key in group.keys
        names.push(settingsUiTankLifeLabel(key))
    end for
    names.push(tr("Back to Tank Life"))
    settingsUiShowPlaces(names, tr("%1: %2").replace("%1", tr("Tank Life")).replace("%2", group.title))
    settingsUiPlaceFocused()
end sub

function settingsUiTankLifeLabel(key as string) as string
    value = m.lifeShown[m.values[key]]
    if not settingsTankLifeAvailable(m.values.density, key) then value = tr("Unavailable in this Detail preset")
    return tr("%1: %2").replace("%1", m.lifeTitles[key]).replace("%2", value)
end function

sub settingsUiTankLifeSelected(selected as integer)
    keys = m.lifeGroups[m.lifeGroupIndex].keys
    if selected = keys.count() then
        settingsUiTankLife(m.lifeGroupIndex)
    else if selected < keys.count() then
        key = keys[selected]
        if not settingsTankLifeAvailable(m.values.density, key) then return
        m.values[key] = settingsStep(key, m.values[key], 1)
        settingsSave(m.store, m.values)
        m.places.content.getChild(selected).title = settingsUiTankLifeLabel(key)
    end if
end sub

sub settingsUiLocation()
    dialog = CreateObject("roSGNode", "Dialog")
    dialog.title = tr("Solar location")
    dialog.message = tr("Choose a ZIP, nearby city, or coordinates. Keep your Roku time zone correct. Location stays on this device.")
    dialog.buttons = [tr("US ZIP code"), tr("Country / city"), tr("Custom coordinates"), tr("Cancel")]
    dialog.observeField("buttonSelected", "settingsUiLocationSelected")
    dialog.observeField("wasClosed", "settingsUiDialogClosed")
    m.top.dialog = dialog
end sub

sub settingsUiLocationSelected(event as object)
    choice = event.getData()
    dialog = m.top.dialog
    dialog.close = true
    if choice = 0 then
        keyboard = CreateObject("roSGNode", "StandardKeyboardDialog")
        keyboard.title = tr("US ZIP code")
        keyboard.message = [tr("Enter five digits, then select Save ZIP below the keyboard.")]
        keyboard.keyboardDomain = "numeric"
        keyboard.buttons = [tr("Save ZIP"), tr("Use remote digits"), tr("Cancel")]
        keyboard.observeField("buttonSelected", "settingsUiZipKeyboardSelected")
        keyboard.observeField("wasClosed", "settingsUiDialogClosed")
        m.top.dialog = keyboard
    else if choice = 1 then
        settingsUiCountries()
    else if choice = 2 then
        keyboard = CreateObject("roSGNode", "StandardKeyboardDialog")
        keyboard.title = tr("Latitude, longitude")
        keyboard.message = [tr("Example: 35.2271,-80.8431. Select Save below the keyboard.")]
        keyboard.text = m.location.text
        keyboard.buttons = [tr("Save"), tr("Cancel")]
        keyboard.observeField("buttonSelected", "settingsUiCoordinatesSelected")
        keyboard.observeField("wasClosed", "settingsUiDialogClosed")
        m.top.dialog = keyboard
    end if
end sub

sub settingsUiZipKeyboardSelected(event as object)
    dialog = m.top.dialog
    choice = event.getData()
    if choice = 0 then
        loc = locationZipRead(dialog.text.trim())
        if loc = invalid then
            dialog.title = tr("ZIP not found")
            dialog.message = [tr("Use five digits including leading zeros. Some ZIPs need city / coordinates instead.")]
            return
        end if
        settingsLocationSave(m.store, loc.text)
        m.location = settingsLocationLoad(m.store)
        settingsUiRefresh()
    end if
    dialog.close = true
    if choice = 1 then
        m.zipDigits = [0, 0, 0, 0, 0]
        settingsUiZipDigits(0)
    end if
end sub

sub settingsUiZipDigits(focus as integer)
    m.placeMode = "zip"
    names = []
    for i = 0 to 4
        names.push(tr("Digit %1: %2").replace("%1", (i + 1).toStr()).replace("%2", m.zipDigits[i].toStr()))
    end for
    names.push(tr("Save ZIP: %1").replace("%1", locationZipDigits(m.zipDigits)))
    names.push(tr("Cancel"))
    settingsUiShowPlaces(names, tr("ZIP %1 - OK cycles each digit 0-9").replace("%1", locationZipDigits(m.zipDigits)))
    m.places.jumpToItem = focus
    m.top.findNode("hint").text = tr("Up / down selects a digit. OK changes it. Then choose Save ZIP.")
end sub

sub settingsUiZipSelected(selected as integer)
    if selected < 5 then
        m.zipDigits[selected] = (m.zipDigits[selected] + 1) mod 10
        settingsUiZipDigits(selected)
    else if selected = 5 then
        loc = locationZipRead(locationZipDigits(m.zipDigits))
        if loc = invalid then
            m.top.findNode("subtitle").text = tr("ZIP not found. Change digits, or Cancel and use city / coordinates.")
            return
        end if
        settingsLocationSave(m.store, loc.text)
        settingsUiEndPlaces()
    else if selected = 6 then
        settingsUiEndPlaces()
    end if
end sub

sub settingsUiCountries()
    m.countryRows = ParseJson(ReadAsciiFile("pkg:/config/location/countries.json"))
    if m.countryRows = invalid then return
    m.placeMode = "country"
    names = [tr("Cancel")]
    for each row in m.countryRows
        names.push(settingsUiCountryName(row[0]))
    end for
    settingsUiShowPlaces(names, tr("Choose country / territory"))
end sub

sub settingsUiShowPlaces(names as object, title as string, focusRow = 0 as integer)
    content = CreateObject("roSGNode", "ContentNode")
    for each name in names
        content.createChild("ContentNode").title = name
    end for
    if m.placeMode = "tankLifeGroups" or m.placeMode = "tankLifeOptions" then
        m.places.itemSize = [980, m.rowH]
        m.places.numRows = names.count()
    else
        m.places.itemSize = [980, 80]
        m.places.numRows = 5
    end if
    m.places.content = content
    m.places.jumpToItem = focusRow
    m.options.visible = false
    m.places.visible = true
    m.top.findNode("subtitle").text = title
    m.places.setFocus(true)
end sub

' Describe the highlighted Tank Life option in the footer.
sub settingsUiPlaceFocused()
    if m.placeMode <> "tankLifeOptions" then return
    keys = m.lifeGroups[m.lifeGroupIndex].keys
    row = m.places.itemFocused
    hint = invalid
    if row >= 0 and row < keys.count() then hint = m.lifeHints[keys[row]]
    if hint = invalid then hint = tr("Auto follows Detail. Changes apply at next launch.")
    m.top.findNode("hint").text = hint
end sub

sub settingsUiPlaceSelected()
    selected = m.places.itemSelected
    if selected < 0 then return
    if m.placeMode = "tankLifeGroups" then
        settingsUiTankLifeGroup(selected)
        return
    end if
    if m.placeMode = "tankLifeOptions" then
        settingsUiTankLifeSelected(selected)
        return
    end if
    if m.placeMode = "zip" then
        settingsUiZipSelected(selected)
        return
    end if
    if m.placeMode = "country" then
        if selected = 0 then
            settingsUiEndPlaces()
            return
        end if
        if selected > m.countryRows.count() then return
        country = m.countryRows[selected - 1]
        m.cityRows = ParseJson(ReadAsciiFile("pkg:/config/location/cities-" + country[1] + ".json"))
        if m.cityRows = invalid then return
        m.placeMode = "city"
        names = [tr("Back to countries")]
        for each city in m.cityRows
            names.push(city[0])
        end for
        settingsUiShowPlaces(names, tr("%1 - choose a nearby city").replace("%1", settingsUiCountryName(country[0])))
    else
        if selected = 0 then
            settingsUiCountries()
            return
        end if
        if selected > m.cityRows.count() then return
        loc = locationCityCoordinates(m.cityRows[selected - 1])
        if loc <> invalid then settingsLocationSave(m.store, loc.text)
        settingsUiEndPlaces()
    end if
end sub

sub settingsUiEndPlaces()
    m.zipDigits = invalid
    m.placeMode = ""
    m.top.findNode("hint").text = tr("OK changes a value. Up / down moves. Back saves and exits.")
    m.countryRows = invalid
    m.cityRows = invalid
    m.places.content = invalid
    m.places.visible = false
    m.options.visible = true
    m.top.findNode("subtitle").text = tr("Screensaver settings")
    m.location = settingsLocationLoad(m.store)
    settingsUiRefresh()
    m.options.setFocus(true)
end sub

sub settingsUiCoordinatesSelected(event as object)
    dialog = m.top.dialog
    if event.getData() = 0 then
        if not settingsLocationSave(m.store, dialog.text) then
            dialog.title = tr("Invalid coordinates")
            dialog.message = [tr("Enter latitude (-90 to 90), longitude (-180 to 180), separated by a comma.")]
            return
        end if
        m.location = settingsLocationLoad(m.store)
        settingsUiRefresh()
    end if
    dialog.close = true
end sub

sub settingsUiDialogClosed()
    if m.places <> invalid and m.places.visible then
        m.places.setFocus(true)
        return
    end if
    if m.top.dialog = invalid then
        m.options.setFocus(true)
    end if
end sub

' Read-only build history. Navigation never changes persisted settings.
sub settingsUiChangelog()
    entry = m.changelogEntries[m.changelogIndex]
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = tr("Changelog: %1").replace("%1", tr(entry.title))
    messages = []
    for each message in entry.message
        messages.push(tr(message))
    end for
    dialog.message = messages
    dialog.bottomMessage = [tr("Development build history, not Roku Store publication dates.")]
    nextLabel = tr("Next entry")
    if m.changelogIndex = m.changelogEntries.count() - 1 then nextLabel = tr("Back to newest")
    dialog.buttons = [nextLabel, tr("Close")]
    dialog.observeField("buttonSelected", "settingsUiChangelogSelected")
    dialog.observeField("wasClosed", "settingsUiDialogClosed")
    m.top.dialog = dialog
end sub

sub settingsUiChangelogSelected(event as object)
    m.top.dialog.close = true
    if event.getData() = 0 then
        m.changelogIndex = (m.changelogIndex + 1) mod m.changelogEntries.count()
        settingsUiChangelog()
    else
        m.changelogEntries = invalid
    end if
end sub

' Preserve the corrected display name even when English uses source fallback.
function settingsUiCountryName(name as string) as string
    if name = "Necw Zealand" then name = "New Zealand"
    return tr(name)
end function

' Read-only local diagnostics. Opening or closing this dialog never shares a report.
sub settingsUiLaunchReport()
    section = CreateObject("roRegistrySection", "ReefTankDiagnostics")
    report = ParseJson(section.read("lastLaunch"))
    validReport = launchReportValid(report)
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = tr("Launch report")
    if validReport then
        if report.status = "render-ready" then dialog.title = tr("Latest successful launch")
        statusText = tr("Render-ready")
        if report.status = "asset-error" then statusText = tr("Asset error")
        if report.status = "timeout" then statusText = tr("Timed out")
        if report.status = "started" then statusText = tr("Started; no outcome recorded")
        if report.status = "memory-pressure" then statusText = tr("Stopped for memory pressure")
        deviceText = tr("Model: %1").replace("%1", report.model) + chr(10)
        osText = launchOsVersionText(report.osVersion)
        if osText = "" then osText = tr("Unavailable")
        deviceText += tr("Roku OS: %1").replace("%1", osText) + chr(10)
        deviceText += tr("Build: %1").replace("%1", report.build)
        elapsedText = tr("App-entry to render-ready: %1 ms")
        if report.status <> "render-ready" then elapsedText = tr("App-entry to stop: %1 ms")
        if report.status = "started" then elapsedText = tr("Attempt recorded after %1 ms")
        dialog.message = [deviceText, elapsedText.replace("%1", report.elapsedMs.toStr()), tr("Status: %1").replace("%1", statusText)]
    else
        dialog.message = [tr("No launch report yet. Run the screensaver, then return here.")]
    end if
    dialog.bottomMessage = [tr("Local only; never shared automatically. Not a certified launch time or independent proof of the first displayed frame.")]
    dialog.buttons = [tr("Close")]
    dialog.observeField("buttonSelected", "settingsUiLaunchReportClosed")
    dialog.observeField("wasClosed", "settingsUiDialogClosed")
    m.top.dialog = dialog
end sub

sub settingsUiLaunchReportClosed()
    if m.top.dialog <> invalid then m.top.dialog.close = true
end sub

' Opt-in capture never sends or automatically shares a report.
sub settingsUiMotionReport()
    status = tr("Record the next run, then leave the tank running for at least 30 seconds.")
    if motionReportIsArmed() then status = tr("Armed for the next run. Leave the tank running for at least 30 seconds.")
    settingsUiMotionReportShow(status)
end sub

sub settingsUiMotionReportShow(status as string)
    report = motionReportRead()
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = tr("Motion Report")
    message = [status]
    if report = invalid then
        message.push(tr("No completed motion report yet."))
    else
        osText = report.os
        if osText = "" then osText = tr("Unavailable")
        deviceText = tr("Model: %1").replace("%1", report.model) + chr(10)
        deviceText += tr("Roku OS: %1").replace("%1", osText) + chr(10)
        deviceText += tr("Build: %1").replace("%1", report.build)
        message.push(tr("Last completed report") + chr(10) + deviceText)
        if report.intervals > 0 then
            timing = tr("Sample: %1 s, %2 intervals").replace("%1", Int(report.durationMs / 1000).toStr()).replace("%2", report.intervals.toStr())
            timing += chr(10) + tr("Gaps of 50 ms or more: %1").replace("%1", report.longGaps.toStr())
            timing += chr(10) + tr("95th percentile at most %1 ms; longest %2 ms").replace("%1", report.p95IntervalMs.toStr()).replace("%2", report.maxIntervalMs.toStr())
            message.push(timing)
        else
            message.push(tr("No animation intervals recorded. Try another run."))
        end if
    end if
    dialog.message = message
    dialog.bottomMessage = [tr("Local only. Samples animation timing, not displayed FPS.")]
    action = tr("Record next run")
    if motionReportIsArmed() then action = tr("Cancel recording")
    buttons = [action]
    if report <> invalid and report.schema = 2 then buttons.push(tr("Timing details"))
    if report <> invalid then buttons.push(tr("Recorded settings"))
    buttons.push(tr("Close"))
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "settingsUiMotionReportSelected")
    dialog.observeField("wasClosed", "settingsUiDialogClosed")
    m.top.dialog = dialog
end sub

sub settingsUiMotionReportSelected(event as object)
    choice = event.getData()
    dialog = m.top.dialog
    details = dialog.buttons.count() >= 3
    timing = dialog.buttons.count() = 4
    dialog.close = true
    if choice = 0 then
        if motionReportIsArmed() then
            if motionReportDisarm() then
                settingsUiMotionReportShow(tr("Recording canceled."))
            else
                settingsUiMotionReportShow(tr("Could not change the recording setting."))
            end if
        else
            if motionReportArmNextRun() then
                settingsUiMotionReport()
            else
                settingsUiMotionReportShow(tr("Could not change the recording setting."))
            end if
        end if
    else if choice = 1 and timing then
        report = motionReportRead()
        if report <> invalid then settingsUiMotionTraceShow(report, 0)
    else if (choice = 1 and details) or (choice = 2 and timing) then
        report = motionReportRead()
        if report <> invalid then settingsUiMotionReportDetails(report, 0)
    end if
end sub

sub settingsUiMotionReportDetails(report as object, section as integer)
    options = report.options
    message = []
    if section = 0 then
        shading = tr("Day")
        if options.isNight = true then shading = tr("Night")
        message.push(settingsUiMotionLine(m.titles.density, m.shown.density[options.detail]))
        message.push(settingsUiMotionLine(m.lifeTitles.fishSchool, m.lifeShown[options.fishSchool]))
        message.push(settingsUiMotionLine(m.lifeTitles.fishPopulation, m.lifeShown[options.fishPopulation]))
        message.push(settingsUiMotionLine(m.lifeTitles.fishMotion, m.lifeShown[options.fishMotion]))
        light = m.shown.nightMode[options.nightMode]
        if light = invalid or light = "" then light = tr("Unavailable")
        message.push(settingsUiMotionLine(m.titles.nightMode, light + " (" + shading + ")"))
        message.push(settingsUiMotionLine(m.titles.drift, settingsUiMotionSwitch(options.drift)))
        message.push(settingsUiMotionLine(m.titles.digitalClock, settingsUiMotionSwitch(options.digitalClock)))
    else
        keys = settingsTankLifeKeys()
        first = (section - 1) * 7
        for i = first to first + 6
            if i < keys.count() then
                key = keys[i]
                value = settingsUiMotionSwitch(options.tankLife[key])
                if key = "fishSchool" and options.tankLife.smallSchool = true then value = m.lifeShown.small
                message.push(settingsUiMotionLine(m.lifeTitles[key], value))
            end if
        end for
    end if
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = tr("Recorded settings")
    dialog.message = message
    nextLabel = tr("More settings")
    if section = 2 then nextLabel = tr("Back to report")
    dialog.buttons = [nextLabel, tr("Close")]
    dialog.addFields({ reportSection: section })
    dialog.observeField("buttonSelected", "settingsUiMotionReportDetailsSelected")
    dialog.observeField("wasClosed", "settingsUiDialogClosed")
    m.top.dialog = dialog
end sub

sub settingsUiMotionReportDetailsSelected(event as object)
    section = m.top.dialog.reportSection
    m.top.dialog.close = true
    if event.getData() <> 0 then return
    report = motionReportRead()
    if section >= 2 or report = invalid then
        settingsUiMotionReport()
    else
        settingsUiMotionReportDetails(report, section + 1)
    end if
end sub

function settingsUiMotionLine(label as string, value as dynamic) as string
    if value = invalid or value = "" then value = tr("Unavailable")
    return tr("%1: %2").replace("%1", label).replace("%2", value)
end function

function settingsUiMotionSwitch(value as dynamic) as string
    if value = true then return tr("On")
    return tr("Off")
end function

sub settingsUiMotionTraceShow(report as object, section as integer)
    trace = report.trace
    message = []
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = tr("Timing details")
    if section = 0 then
        message.push(tr("Callback gaps: %1 at 25 ms or more; %2 at 34 ms or more").replace("%1", trace.gaps25.toStr()).replace("%2", trace.gaps33.toStr()))
        message.push(tr("Gap pairs about 1–2 seconds apart: %1 of %2").replace("%1", trace.cadence.toStr()).replace("%2", trace.gapPairs.toStr()))
        for each key in ["Fish", "School"]
            row = trace.handoffs[key]
            if row <> invalid then message.push(key + ": " + tr("%1 of %2 handoffs were at least 16 ms late; worst %3 ms").replace("%1", row.lateCount.toStr()).replace("%2", row.count.toStr()).replace("%3", row.maxLateMs.toStr()))
        end for
        largest = invalid
        for each sample in trace.examples
            if largest = invalid or sample.gap > largest.gap then largest = sample
        end for
        if largest <> invalid and largest.overlap > 0 then
            message.push(tr("Largest gap: %1 ms; %2 overlapped by %3 ms").replace("%1", largest.gap.toStr()).replace("%2", largest.label).replace("%3", largest.overlap.toStr()))
        end if
    else
        keys = trace.spans.keys()
        keys.sort()
        first = (section - 1) * 5
        for i = first to first + 4
            if i < keys.count() then
                key = keys[i]
                row = trace.spans[key]
                message.push(key + ": " + tr("max %1 ms, total %2 ms, %3 calls").replace("%1", row.maxMs.toStr()).replace("%2", row.totalMs.toStr()).replace("%3", row.count.toStr()))
            end if
        end for
    end if
    dialog.message = message
    nextLabel = tr("More timing")
    if section * 5 >= trace.spans.count() then nextLabel = tr("Back to report")
    dialog.buttons = [nextLabel, tr("Close")]
    dialog.addFields({ traceSection: section })
    dialog.observeField("buttonSelected", "settingsUiMotionTraceSelected")
    dialog.observeField("wasClosed", "settingsUiDialogClosed")
    m.top.dialog = dialog
end sub

sub settingsUiMotionTraceSelected(event as object)
    section = m.top.dialog.traceSection
    m.top.dialog.close = true
    if event.getData() <> 0 then return
    report = motionReportRead()
    if report = invalid or report.schema <> 2 or section * 5 >= report.trace.spans.count() then
        settingsUiMotionReport()
    else
        settingsUiMotionTraceShow(report, section + 1)
    end if
end sub
