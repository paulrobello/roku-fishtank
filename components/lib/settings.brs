' Reef Tank settings storage (P5.1).
'
' String settings persisted in the "ReefTank" registry section:
'   nightMode  auto | day | night   (default auto)
'   density    potato | low | normal | high (default normal)
'   drift      on | off             (default on)
'   driftSpeed  slow | medium | fast (default medium)
'   digitalClock on | off           (default off)
'   clockShimmer on | off           (default off)
'   clockFormat device | 12h | 24h   (default device)
'   Tank Life options: auto | on | off (default auto); Fish School also has small.
'   fishPopulation auto | fewer    (default auto)
'   fishMotion     auto | gentle   (default auto)
'   fishTurning    off | on        (default off; off keeps every fish swimming one way while on screen, see steer.brs steerHold)
' A missing or unrecognised stored value reads as the default.
'
' A store is any object with read(key) as string, write(key, value) and flush().
' roRegistrySection satisfies it on the device and under brs-cli; settingsMemoryStore()
' is an assocarray-backed store for tests.

function settingsDefaults() as object
    defaults = { nightMode: "auto", density: "normal", drift: "on", driftSpeed: "medium", digitalClock: "off", clockShimmer: "off", clockFormat: "device", fishPopulation: "auto", fishMotion: "auto", fishTurning: "off" }
    for each key in settingsTankLifeKeys()
        defaults[key] = "auto"
    end for
    return defaults
end function

' Allowed values per key, in the order the settings screen cycles through them.
function settingsOptions() as object
    options = {
        nightMode: ["auto", "day", "night"]
        density: ["potato", "low", "normal", "high"]
        drift: ["on", "off"]
        driftSpeed: ["slow", "medium", "fast"]
        digitalClock: ["off", "on"]
        clockShimmer: ["off", "on"]
        clockFormat: ["device", "12h", "24h"]
        fishPopulation: ["auto", "fewer"]
        fishMotion: ["auto", "gentle"]
        fishTurning: ["off", "on"]
    }
    for each key in settingsTankLifeKeys()
        options[key] = ["auto", "on", "off"]
    end for
    options.fishSchool = ["auto", "on", "small", "off"]
    return options
end function

function settingsKeys() as object
    keys = ["nightMode", "density", "drift", "driftSpeed", "digitalClock", "clockFormat", "clockShimmer", "fishPopulation", "fishMotion", "fishTurning"]
    keys.append(settingsTankLifeKeys())
    return keys
end function

function settingsTankLifeKeys() as object
    return ["bubbles", "seaweed", "shrimp", "crab", "glow", "caustics", "godRays", "fishSchool", "layeredCoral", "archSwimmer", "anemone", "starfish", "lionfish"]
end function

function settingsTankLifeAvailable(detail as string, key as string) as boolean
    if key = "fishMotion" or key = "fishTurning" then return true
    if detail = "potato" then return false
    if detail = "low" and (key = "caustics" or key = "godRays") then return false
    return true
end function

' Resolve against the actual launch preset, never overwrite a saved preference.
function settingsTankLifePlan(detail as string, values as object) as object
    plan = {}
    for each key in settingsTankLifeKeys()
        available = settingsTankLifeAvailable(detail, key)
        defaultOn = detail <> "low" or key = "seaweed"
        value = values[key]
        plan[key] = available and (value = "on" or (key = "fishSchool" and value = "small") or (value <> "off" and defaultOn))
    end for
    ' The anemone has nothing to sit against once the layered coral is off.
    plan.anemone = plan.anemone and plan.layeredCoral
    plan.smallSchool = plan.fishSchool and values.fishSchool = "small"
    plan.fewerFish = settingsTankLifeAvailable(detail, "fishPopulation") and values.fishPopulation = "fewer"
    plan.gentleMotion = values.fishMotion = "gentle"
    plan.oneWayFish = values.fishTurning = "off"
    return plan
end function

' The device store: the ReefTank registry section.
function settingsRegistryStore() as object
    return createObject("roRegistrySection", "ReefTank")
end function

function settingsMemoryStore() as object
    return {
        data: {}
        read: function(key as string) as string
            v = m.data[key]
            if v = invalid then return ""
            return v
        end function
        write: function(key as string, value as string) as boolean
            m.data[key] = value
            return true
        end function
        flush: function() as boolean
            return true
        end function
    }
end function

' Returns all setting values, defaulting anything missing or invalid.
function settingsLoad(store as object) as object
    values = settingsDefaults()
    opts = settingsOptions()
    for each key in settingsKeys()
        if key = "density" then
            values.density = settingsReadDensity(store)
        else
            stored = store.read(key)
            if settingsIndexOf(opts[key], stored) >= 0 then values[key] = stored
        end if
    end for
    return values
end function

' Writes every valid entry of values (invalid or missing ones are stored as defaults)
' and flushes. Returns the values as stored.
function settingsSave(store as object, values as object) as object
    clean = settingsDefaults()
    opts = settingsOptions()
    for each key in settingsKeys()
        v = values[key]
        if v <> invalid and settingsIndexOf(opts[key], v) >= 0 then clean[key] = v
        if key = "density" then
            store.write("detailProfile", clean.density)
        else
            store.write(key, clean[key])
        end if
    end for
    store.flush()
    return clean
end function

' Canonical Detail (0.2.6) wins. Before saving it, resolve 0.2.5 density
' first, then the older toggle. Leave old keys intact for rollback.
function settingsReadDensity(store as object) as string
    chosen = store.read("detailProfile")
    if settingsIndexOf(settingsOptions().density, chosen) >= 0 then return chosen
    oldChoice = settingsLegacyDetail(store.read("densityProfile"))
    if oldChoice <> "" then return oldChoice
    if store.read("potatoMode") = "on" then return "potato"
    oldChoice = settingsLegacyDetail(store.read("density"))
    if oldChoice <> "" then return oldChoice
    return "normal"
end function

function settingsLegacyDetail(value as string) as string
    if value = "potato" then return "potato"
    if value = "calm" then return "normal"
    if value = "normal" or value = "busy" then return "high"
    return ""
end function

' Index of value in the allowed list for key, or -1 when it is not allowed.
function settingsIndexOf(list as object, value as dynamic) as integer
    if type(value) <> "String" and type(value) <> "roString" then return -1
    for i = 0 to list.count() - 1
        if list[i] = value then return i
    end for
    return -1
end function

' The value one step (+1 or -1) from the current one for key, wrapping around.
function settingsStep(key as string, current as string, dir as integer) as string
    list = settingsOptions()[key]
    n = list.count()
    i = settingsIndexOf(list, current)
    if i < 0 then i = 0
    return list[(i + dir + n) mod n]
end function

function settingsDriftChoice(values as object) as string
    if values.drift = "off" then return "off"
    return values.driftSpeed
end function

sub settingsCycleDrift(values as object)
    choice = settingsDriftChoice(values)
    if choice = "fast" then
        values.drift = "off"
    else
        values.drift = "on"
        if choice = "off" then
            values.driftSpeed = "slow"
        else
            values.driftSpeed = settingsStep("driftSpeed", choice, 1)
        end if
    end if
end sub

' Each choice follows the same path and extents; only time changes.
function settingsDriftPeriodScale(choice as string) as integer
    if choice = "fast" then return 1
    if choice = "slow" then return 8
    return 2
end function

' Maps stored settings to the ReefTank interface fields (P5.3):
' { density: "potato"|"low"|"normal"|"high", drift: boolean, nightMode: "auto"|"day"|"night" }.
' Anything missing or unrecognised maps to the default, so the plan is always complete.
function settingsApplyPlan(values as dynamic) as object
    defaults = settingsDefaults()
    opts = settingsOptions()
    clean = {}
    for each key in settingsKeys()
        v = invalid
        if type(values) = "roAssociativeArray" then v = values[key]
        if settingsIndexOf(opts[key], v) >= 0 then clean[key] = v else clean[key] = defaults[key]
    end for
    return { density: clean.density, drift: clean.drift = "on", nightMode: clean.nightMode, digitalClockEnabled: clean.digitalClock = "on", clockFormat: clean.clockFormat }
end function

' Applies the stored settings to a ReefTank scene node (call before the fish are built).
' The nightMode field belongs to the night-mode work and is only written when it exists.
function settingsApplyToScene(scene as object, store as object) as object
    values = settingsLoad(store)
    plan = settingsApplyPlan(values)
    scene.density = plan.density
    scene.drift = plan.drift
    if scene.hasField("nightMode") then scene.nightMode = plan.nightMode
    if scene.hasField("digitalClockEnabled") then scene.digitalClockEnabled = plan.digitalClockEnabled
    if scene.hasField("clockFormat") then scene.clockFormat = plan.clockFormat
    print "SETTINGS applied density="; plan.density; " drift="; plan.drift; " nightMode="; plan.nightMode
    return values
end function

' Location stays on-device and is deliberately separate from the cycling preferences.
function settingsLocationParse(value as dynamic) as dynamic
    if type(value) <> "String" and type(value) <> "roString" then return invalid
    if value.len() > 40 then return invalid
    parts = value.split(",")
    if parts.count() <> 2 then return invalid
    number = CreateObject("roRegex", "^[+-]?[0-9]+([.][0-9]+)?$", "")
    latText = parts[0].trim()
    lonText = parts[1].trim()
    if not number.isMatch(latText) or not number.isMatch(lonText) then return invalid
    lat = latText.toFloat()
    lon = lonText.toFloat()
    if lat < -90 or lat > 90 or lon < -180 or lon > 180 then return invalid
    return { latitude: lat, longitude: lon, text: latText + "," + lonText }
end function

function settingsLocationLoad(store as object) as object
    loc = settingsLocationParse(store.read("solarLocation"))
    if loc = invalid then loc = settingsLocationParse("38.68,-121.77")
    return loc
end function

function settingsLocationSave(store as object, value as dynamic) as boolean
    loc = settingsLocationParse(value)
    if loc = invalid then return false
    store.write("solarLocation", loc.text)
    store.flush()
    return true
end function

function settingsLocationLabel(loc as object) as string
    if Abs(loc.latitude - 38.68) < 0.0001 and Abs(loc.longitude + 121.77) < 0.0001 then return "Woodland, CA"
    if Abs(loc.latitude - 35.2271) < 0.0001 and Abs(loc.longitude + 80.8431) < 0.0001 then return "Charlotte, NC"
    return loc.text
end function
