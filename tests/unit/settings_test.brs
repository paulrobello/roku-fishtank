' Unit tests for components/lib/settings.brs (P5.1).
' The registry tests use the real roRegistrySection("ReefTank") that brs-cli provides
' and restore the section's keys when done.

function settingsTestSuite() as object
    return {
        name: "settings"
        tests: [
            { name: "defaultsOnEmptyStore", fn: settingsTest_defaultsOnEmptyStore }
            { name: "roundTrip", fn: settingsTest_roundTrip }
            { name: "invalidStoredFallsBack", fn: settingsTest_invalidStoredFallsBack }
            { name: "partialStoreKeepsOtherDefaults", fn: settingsTest_partialStore }
            { name: "saveSanitisesInvalid", fn: settingsTest_saveSanitisesInvalid }
            { name: "stepWraps", fn: settingsTest_stepWraps }
            { name: "driftSpeed", fn: settingsTest_driftSpeed }
            { name: "registryRoundTrip", fn: settingsTest_registryRoundTrip }
            { name: "applyPlanDefaults", fn: settingsTest_applyPlanDefaults }
            { name: "applyPlanMapsValues", fn: settingsTest_applyPlanMapsValues }
            { name: "applyPlanRejectsInvalid", fn: settingsTest_applyPlanRejectsInvalid }
            { name: "applyToScene", fn: settingsTest_applyToScene }
            { name: "clockFormat", fn: settingsTest_clockFormat }
            { name: "tankLifePresetAndSavedOverrides", fn: settingsTest_tankLife }
            { name: "motionOptions", fn: settingsTest_motionOptions }
        ]
    }
end function

sub settingsTest_defaultsOnEmptyStore(t as object)
    v = settingsLoad(settingsMemoryStore())
    assertEqual(t, v.nightMode, "auto", "nightMode")
    assertEqual(t, v.density, "normal", "density")
    assertEqual(t, v.drift, "on", "drift")
end sub

sub settingsTest_roundTrip(t as object)
    store = settingsMemoryStore()
    settingsSave(store, { nightMode: "night", density: "high", drift: "off" })
    v = settingsLoad(store)
    assertEqual(t, v.nightMode, "night", "nightMode")
    assertEqual(t, v.density, "high", "density")
    assertEqual(t, v.drift, "off", "drift")
end sub

sub settingsTest_invalidStoredFallsBack(t as object)
    store = settingsMemoryStore()
    store.write("nightMode", "midnight")
    store.write("density", "BUSY")
    store.write("drift", "")
    v = settingsLoad(store)
    assertEqual(t, v.nightMode, "auto", "nightMode")
    assertEqual(t, v.density, "normal", "density")
    assertEqual(t, v.drift, "on", "drift")
end sub

sub settingsTest_partialStore(t as object)
    store = settingsMemoryStore()
    store.write("detailProfile", "low")
    v = settingsLoad(store)
    assertEqual(t, v.density, "low", "density")
    assertEqual(t, v.nightMode, "auto", "nightMode")
    assertEqual(t, v.drift, "on", "drift")
end sub

sub settingsTest_saveSanitisesInvalid(t as object)
    store = settingsMemoryStore()
    saved = settingsSave(store, { nightMode: "dusk", density: 5, drift: "off" })
    assertEqual(t, saved.nightMode, "auto", "saved nightMode")
    assertEqual(t, saved.density, "normal", "saved density")
    assertEqual(t, store.read("nightMode"), "auto", "stored nightMode")
    assertEqual(t, store.read("drift"), "off", "stored drift")
end sub

sub settingsTest_stepWraps(t as object)
    assertEqual(t, settingsStep("nightMode", "auto", 1), "day", "auto +1")
    assertEqual(t, settingsStep("nightMode", "night", 1), "auto", "night +1 wraps")
    assertEqual(t, settingsStep("density", "low", -1), "potato", "low steps back to Potato")
    assertEqual(t, settingsStep("drift", "on", 1), "off", "on +1")
    assertEqual(t, settingsStep("drift", "off", 1), "on", "off +1 wraps")
    assertEqual(t, settingsStep("drift", "bogus", 1), "off", "invalid current counts as first")
end sub

sub settingsTest_applyPlanDefaults(t as object)
    plan = settingsApplyPlan(settingsLoad(settingsMemoryStore()))
    assertEqual(t, plan.density, "normal", "density")
    assertEqual(t, plan.drift, true, "drift")
    assertEqual(t, plan.nightMode, "auto", "nightMode")
end sub

sub settingsTest_applyPlanMapsValues(t as object)
    store = settingsMemoryStore()
    settingsSave(store, { nightMode: "night", density: "low", drift: "off" })
    plan = settingsApplyPlan(settingsLoad(store))
    assertEqual(t, plan.density, "low", "density")
    assertEqual(t, plan.drift, false, "drift")
    assertEqual(t, plan.nightMode, "night", "nightMode")
    assertEqual(t, settingsApplyPlan({ nightMode: "day", density: "high", drift: "on" }).nightMode, "day", "day")
end sub

sub settingsTest_applyPlanRejectsInvalid(t as object)
    plan = settingsApplyPlan({ nightMode: "dusk", density: 5, drift: "maybe" })
    assertEqual(t, plan.density, "normal", "density")
    assertEqual(t, plan.drift, true, "drift")
    assertEqual(t, plan.nightMode, "auto", "nightMode")
    empty = settingsApplyPlan(invalid)
    assertEqual(t, empty.density, "normal", "invalid input density")
end sub

sub settingsTest_applyToScene(t as object)
    ' A stand-in for the ReefTank node: with and without the nightMode field.
    scene = {
        density: "normal", drift: true, hasField: function(name as string) as boolean
            return m[name] <> invalid
        end function
    }
    store = settingsMemoryStore()
    settingsSave(store, { nightMode: "night", density: "low", drift: "off" })
    settingsApplyToScene(scene, store)
    assertEqual(t, scene.density, "low", "density applied")
    assertEqual(t, scene.drift, false, "drift applied")
    assertEqual(t, scene.nightMode, invalid, "no nightMode field, none written")

    scene.nightMode = "auto"
    settingsApplyToScene(scene, store)
    assertEqual(t, scene.nightMode, "night", "nightMode applied when the field exists")
end sub

sub settingsTest_registryRoundTrip(t as object)
    section = settingsRegistryStore()
    keys = settingsKeys()
    keys.push("detailProfile")
    keys.push("densityProfile")
    keys.push("potatoMode")
    saved = {}
    ' Preserve exact fixture state, including legacy and canonical raw keys.
    for each key in keys
        if section.exists(key) then saved[key] = section.read(key)
        section.delete(key)
    end for
    section.flush()
    assertEqual(t, settingsLoad(settingsRegistryStore()).density, "normal", "empty registry density")

    settingsSave(settingsRegistryStore(), { nightMode: "day", density: "low", drift: "off" })
    v = settingsLoad(settingsRegistryStore())
    assertEqual(t, v.nightMode, "day", "nightMode")
    assertEqual(t, v.density, "low", "density")
    assertEqual(t, v.drift, "off", "drift")

    for each key in keys
        section.delete(key)
        if saved.doesExist(key) then section.write(key, saved[key])
    end for
    section.flush()
end sub

sub settingsTest_clockFormat(t as object)
    store = settingsMemoryStore()
    assertEqual(t, settingsLoad(store).clockFormat, "device", "missing format uses device")
    for each value in ["device", "12h", "24h"]
        settingsSave(store, { clockFormat: value })
        assertEqual(t, settingsLoad(store).clockFormat, value, "format persists")
        assertEqual(t, settingsApplyPlan(settingsLoad(store)).clockFormat, value, "format maps to scene")
    end for
    store.write("clockFormat", "12-hour")
    assertEqual(t, settingsLoad(store).clockFormat, "device", "invalid stored format")
    assertEqual(t, settingsSave(store, { clockFormat: 24 }).clockFormat, "device", "non-string sanitized")
    assertEqual(t, settingsApplyPlan({ clockFormat: "bogus" }).clockFormat, "device", "invalid plan sanitized")
    assertEqual(t, settingsStep("clockFormat", "device", 1), "12h", "device to 12h")
    assertEqual(t, settingsStep("clockFormat", "12h", 1), "24h", "12h to 24h")
    assertEqual(t, settingsStep("clockFormat", "24h", 1), "device", "24h wraps to device")
    assertEqual(t, settingsStep("clockFormat", "device", -1), "24h", "reverse wraps")
    scene = {
        density: "normal", drift: true, clockFormat: "device", hasField: function(name as string) as boolean
            return m[name] <> invalid
        end function
    }
    settingsSave(store, { clockFormat: "24h" })
    settingsApplyToScene(scene, store)
    assertEqual(t, scene.clockFormat, "24h", "format applied when field exists")
end sub

sub settingsTest_tankLife(t as object)
    store = settingsMemoryStore()
    values = settingsLoad(store)
    for each key in settingsTankLifeKeys()
        assertEqual(t, values[key], "auto", key + " defaults to Auto")
        assertEqual(t, settingsTankLifePlan("potato", values)[key], false, key + " Potato remains lean")
        assertEqual(t, settingsTankLifePlan("normal", values)[key], true, key + " Normal unchanged")
        assertEqual(t, settingsTankLifePlan("high", values)[key], true, key + " High unchanged")
        assertEqual(t, settingsTankLifePlan("low", values)[key], key = "seaweed", key + " Low unchanged")
        assertEqual(t, settingsStep(key, "auto", 1), "on", key + " Auto to On")
        afterOn = "off"
        if key = "fishSchool" then afterOn = "small"
        assertEqual(t, settingsStep(key, "on", 1), afterOn, key + " cycle after On")
        assertEqual(t, settingsStep(key, "off", 1), "auto", key + " Off to Auto")
    end for
    for each key in settingsTankLifeKeys()
        values[key] = "off"
    end for
    allOff = settingsTankLifePlan("normal", settingsSave(store, values))
    for each key in settingsTankLifeKeys()
        assertEqual(t, allOff[key], false, key + " Off on Normal")
    end for
    for each key in ["fishSchool", "layeredCoral", "archSwimmer", "anemone", "starfish", "lionfish"]
        values[key] = "on"
        if key = "anemone" then values.layeredCoral = "on"
        assertEqual(t, settingsTankLifePlan("low", settingsSave(store, values))[key], true, key + " Low opt-in")
        assertEqual(t, settingsTankLifePlan("potato", settingsLoad(store))[key], false, key + " Potato allocation guard")
        values[key] = "off"
        if key = "anemone" then values.layeredCoral = "off"
    end for
    values.bubbles = "on"
    values.seaweed = "off"
    values.crab = "on"
    values.shrimp = "off"
    values.glow = "on"
    settingsSave(store, values)
    values = settingsLoad(store)
    low = settingsTankLifePlan("low", values)
    assertTrue(t, low.bubbles and low.crab, "Low supports independent opt-ins")
    assertTrue(t, not low.shrimp and not low.seaweed, "Low honors Off")
    assertTrue(t, low.glow, "Low enables Glow only by explicit opt-in")
    assertTrue(t, not low.fishSchool, "Glow does not opt in to Low fish school")
    assertTrue(t, not settingsTankLifePlan("potato", values).glow, "Potato blocks Glow even with saved On")
    assertTrue(t, settingsTankLifePlan("normal", values).glow, "Glow preference carries across supported presets")
    values.glow = "off"
    assertTrue(t, not settingsTankLifePlan("low", settingsSave(store, values)).glow, "Low honors Glow Off")
    values.caustics = "off"
    values.godRays = "on"
    values = settingsSave(store, values)
    assertEqual(t, settingsLoad(store).caustics, "off", "caustics preference persists")
    assertEqual(t, settingsLoad(store).godRays, "on", "rays preference persists")
    assertTrue(t, not settingsTankLifePlan("normal", values).caustics and settingsTankLifePlan("normal", values).godRays, "independent lighting")
    values.caustics = "on"
    low = settingsTankLifePlan("low", values)
    assertTrue(t, not low.caustics and not low.godRays, "Low ignores explicit lighting On")
    store.write("glow", "bad")
    assertEqual(t, settingsLoad(store).glow, "auto", "invalid stored option defaults")
    store.write("ripples", "on")
    values = settingsSave(store, settingsLoad(store))
    assertTrue(t, values.ripples = invalid, "a stored ripples value has no effect")
    assertTrue(t, settingsTankLifePlan("normal", values).ripples = invalid, "the plan has no ripples")
    assertEqual(t, store.read("ripples"), "on", "a stored ripples value is not deleted")
end sub

sub settingsTest_motionOptions(t as object)
    store = settingsMemoryStore()
    assertEqual(t, settingsLoad(store).fishPopulation, "auto", "new population default")
    assertEqual(t, settingsLoad(store).fishMotion, "auto", "new motion default")
    assertEqual(t, settingsStep("fishSchool", "small", 1), "off", "school size cycles")
    values = settingsSave(store, { fishSchool: "small", fishPopulation: "fewer", fishMotion: "gentle", glow: "off" })
    assertEqual(t, settingsLoad(store).fishSchool, "small", "Small persists")
    assertEqual(t, settingsLoad(store).fishPopulation, "fewer", "Fewer persists")
    assertEqual(t, settingsLoad(store).fishMotion, "gentle", "Gentle persists")
    for each detail in ["low", "normal", "high"]
        plan = settingsTankLifePlan(detail, values)
        assertTrue(t, plan.fishSchool and plan.smallSchool, "Small opts in to a smaller school")
        assertTrue(t, plan.fewerFish and plan.gentleMotion, "independent motion and population")
        assertTrue(t, not plan.glow, "no effect on Glow")
    end for
    assertTrue(t, settingsTankLifePlan("normal", values).oneWayFish, "turning defaults Off")
    assertEqual(t, settingsLoad(store).fishTurning, "off", "turning default")
    values = settingsSave(store, { fishTurning: "on" })
    assertTrue(t, not settingsTankLifePlan("normal", values).oneWayFish, "turning On persists into the plan")
    assertEqual(t, settingsLoad(store).fishTurning, "on", "turning On is stored")
    assertTrue(t, settingsTankLifePlan("potato", { fishTurning: "off" }).oneWayFish, "turning Off is available on Potato")
    anemone = settingsSave(store, { anemone: "on", layeredCoral: "off" })
    assertTrue(t, not settingsTankLifePlan("normal", anemone).anemone, "no anemone without layered coral")
    anemone = settingsSave(store, { anemone: "on", layeredCoral: "on" })
    assertTrue(t, settingsTankLifePlan("normal", anemone).anemone, "anemone with layered coral")
    values = settingsSave(store, { fishSchool: "small", fishPopulation: "fewer", fishMotion: "gentle", glow: "off" })
    potato = settingsTankLifePlan("potato", values)
    assertTrue(t, not potato.fishSchool and not potato.smallSchool and not potato.fewerFish, "Potato population unchanged")
    assertTrue(t, potato.gentleMotion, "Gentle is available on Potato")
end sub

sub settingsTest_driftSpeed(t as object)
    store = settingsMemoryStore()
    assertEqual(t, settingsDriftChoice(settingsLoad(store)), "medium", "legacy on defaults to Medium")
    store.write("drift", "off")
    store.write("driftSpeed", "bogus")
    values = settingsLoad(store)
    assertEqual(t, settingsDriftChoice(values), "off", "legacy off stays off")
    assertEqual(t, values.driftSpeed, "medium", "invalid speed falls back")
    for each choice in ["slow", "medium", "fast", "off"]
        settingsCycleDrift(values)
        settingsSave(store, values)
        values = settingsLoad(store)
        assertEqual(t, settingsDriftChoice(values), choice, "setting persists after cycling")
    end for
    assertEqual(t, settingsDriftPeriodScale("slow"), 8, "slow one-eighth speed")
    assertEqual(t, settingsDriftPeriodScale("medium"), 2, "medium half speed")
    assertEqual(t, settingsDriftPeriodScale("fast"), 1, "fast original speed")
end sub
