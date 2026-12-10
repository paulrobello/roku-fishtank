function potatoTestSuite() as object
    return { name: "potato", tests: [{ name: "allocationPlan", fn: potatoTest_plan }, { name: "motionOptions", fn: potatoTest_motionOptions }, { name: "lionfish", fn: potatoTest_lionfish }, { name: "backdropPan", fn: potatoTest_backdropPan }, { name: "preference", fn: potatoTest_preference }, { name: "catchUp", fn: potatoTest_catchUp }] }
end function

sub potatoTest_plan(t as object)
    cfg = ParseJson(ReadAsciiFile("pkg:/config/scene.json"))
    normalWithoutSchool = reefDetailFishPlan(cfg, "normal", false)
    assertEqual(t, normalWithoutSchool.school, invalid, "Normal school can be disabled")
    assertEqual(t, normalWithoutSchool.nightSchool, invalid, "Normal night school also disabled")
    assertEqual(t, reefDetailFishPlan(cfg, "low", true).school.count, 6, "Low school opt-in")
    assertEqual(t, reefDetailFishPlan(cfg, "potato", true).school, invalid, "Potato still has no school")
    assertTrue(t, reefDetailDecor("normal", cfg.decor[0], false), "Normal without the extra plates still has the backdrop")
    assertTrue(t, not reefDetailDecor("normal", cfg.decor[1], false), "Normal can disable layered decor")
    assertTrue(t, reefDetailDecor("low", cfg.decor[1], true), "Low can enable layered decor")
    modes = ["potato", "low", "normal", "high"]
    expectedFish = [3, 6, 8, 15]
    expectedDecor = [2, 1, cfg.decor.count(), cfg.decor.count()]
    expectedWeed = [0, 1, 4, 4]
    for i = 0 to modes.count() - 1
        name = modes[i]
        plan = reefDetailFishPlan(cfg, name)
        count = 0
        for each entry in plan.lanes
            for each group in entry.groups
                count += group.count
            end for
        end for
        assertEqual(t, count, expectedFish[i], name + " individual fish")
        if reefDetailMinimal(name) then
            assertEqual(t, plan.school, invalid, name + " no day school")
            assertEqual(t, plan.nightSchool, invalid, name + " no night school")
        else
            assertTrue(t, plan.school.count > 0, name + " keeps day school")
            assertTrue(t, plan.nightSchool.count > 0, name + " keeps night school")
        end if
        ids = []
        for each decor in cfg.decor
            if reefDetailDecor(name, decor) then ids.push(decor.id)
        end for
        assertEqual(t, ids.count(), expectedDecor[i], name + " planned decor")
        assertEqual(t, ids[0], "reefBackdrop", name + " visible reef")
        weed = 0
        for each stalk in cfg.seaweed.stalks
            if reefDetailSeaweed(name, stalk) then weed += 1
        end for
        assertEqual(t, weed, expectedWeed[i], name + " live seaweed stalks")
    end for
end sub

sub potatoTest_backdropPan(t as object)
    cfg = ParseJson(ReadAsciiFile("pkg:/config/scene.json"))
    backdrop = cfg.decor[0]
    layer = cfg.layers[0]
    assertEqual(t, backdrop.layer, layer.id, "continuous plate is under a moving layer")
    assertNear(t, reefDetailParallax("low", layer.parallax), 0.8, 0.001, "Low travels with its backdrop")
    assertNear(t, reefDetailParallax("normal", layer.parallax), layer.parallax, 0.001, "other presets unchanged")
    assertNear(t, reefDetailParallax("low", 1), 1, 0.001, "max movement is unchanged")
    assertNear(t, reefDetailParallax("low", 0), 0, 0.001, "fixed backgrounds stay fixed")
    assertNear(t, reefDetailParallax("normal", layer.parallax, true), layer.parallax, 0.001, "layered coral keeps full depth")
    assertNear(t, reefDetailParallax("normal", layer.parallax, false), 0.95, 0.001, "plants pan with the backdrop when coral is off")
    assertNear(t, reefDetailParallax("high", 0, false), 0, 0.001, "fixed layers stay fixed when coral is off")
    offTravel = cfg.drift.amplitude.x * reefDetailParallax("normal", layer.parallax, false)
    assertTrue(t, backdrop.x + offTravel <= 0, "backdrop covers left edge with coral off")
    assertTrue(t, backdrop.x + backdrop.width - offTravel >= cfg.design.width, "backdrop covers right edge with coral off")
    travel = cfg.drift.amplitude.x * reefDetailParallax("low", layer.parallax)
    assertTrue(t, backdrop.x + travel <= 0, "backdrop covers left edge at maximum pan")
    assertTrue(t, backdrop.x + backdrop.width - travel >= cfg.design.width, "backdrop covers right edge at maximum pan")
    assertTrue(t, backdrop.y <= 0 and backdrop.y + backdrop.height >= cfg.design.height, "backdrop alone fills the height")
end sub

sub potatoTest_preference(t as object)
    store = settingsMemoryStore()
    assertEqual(t, settingsLoad(store).density, "normal", "default for a new device")
    store.write("potatoMode", "off")
    store.write("density", "busy")
    assertEqual(t, settingsLoad(store).density, "high", "legacy busy maps to new High")
    store.write("potatoMode", "on")
    store.write("digitalClock", "on")
    store.write("detailProfile", "bogus")
    assertEqual(t, settingsLoad(store).density, "potato", "legacy enabled toggle survives")
    assertEqual(t, store.read("detailProfile"), "bogus", "loading does not write migration")
    old = ["calm", "normal", "busy", "potato"]
    mapped = ["normal", "high", "high", "potato"]
    for i = 0 to old.count() - 1
        store.write("densityProfile", old[i])
        assertEqual(t, settingsLoad(store).density, mapped[i], "0.2.5 choice wins over the older toggle")
    end for
    values = settingsLoad(store)
    values.clockFormat = "24h"
    settingsSave(store, values)
    assertEqual(t, store.read("detailProfile"), "potato", "unrelated save adopts resolved Detail")
    assertEqual(t, settingsLoad(store).clockFormat, "24h", "clock format stays independent")
    assertEqual(t, settingsApplyPlan(settingsLoad(store)).digitalClockEnabled, true, "clock remains enabled")
    values.density = "low"
    settingsSave(store, values)
    assertEqual(t, settingsLoad(store).density, "low", "explicit new choice wins on reload")
    assertEqual(t, store.read("densityProfile"), "potato", "old choice retained for rollback")
    assertEqual(t, store.read("potatoMode"), "on", "old toggle retained for rollback")
    modes = ["potato", "low", "normal", "high", "potato"]
    for i = 0 to modes.count() - 2
        assertEqual(t, settingsStep("density", modes[i], 1), modes[i + 1], "visible menu order")
    end for
end sub

sub potatoTest_catchUp(t as object)
    sample = motionCatchUp(1000, 4, 0, 4, true)
    assertEqual(t, sample.target, 8, "long live gap has bounded work")
    assertEqual(t, sample.discarded, 992, "discard debt without skipping logical ticks")
    nextSample = motionCatchUp(1001, sample.target, sample.discarded, 4, true)
    assertEqual(t, nextSample.target, 9, "next callback advances normally")
    sample = motionCatchUp(1000, 4, 0, 240, false)
    assertEqual(t, sample.target, 244, "preview retains original cap")
    assertEqual(t, sample.discarded, 0, "preview timeline can catch up")
end sub

sub potatoTest_lionfish(t as object)
    cfg = ParseJson(ReadAsciiFile("pkg:/config/scene.json"))
    for each sample in [
        { detail: "normal", setting: invalid, fish: 8, lion: 1 }
        { detail: "normal", setting: false, fish: 7, lion: 0 }
        { detail: "high", setting: invalid, fish: 15, lion: 1 }
        { detail: "high", setting: false, fish: 14, lion: 0 }
        { detail: "low", setting: false, fish: 6, lion: 0 }
        { detail: "low", setting: true, fish: 6, lion: 1 }
        { detail: "potato", setting: true, fish: 3, lion: 0 }
    ]
        plan = reefDetailFishPlan(cfg, sample.detail, invalid, sample.setting)
        allFish = 0
        lions = 0
        for each entry in plan.lanes
            for each group in entry.groups
                allFish += group.count
                if group.species = "lionfish" then lions += group.count
            end for
        end for
        assertEqual(t, allFish, sample.fish, sample.detail + " fish budget")
        assertEqual(t, lions, sample.lion, sample.detail + " lionfish")
    end for
end sub

sub potatoTest_motionOptions(t as object)
    cfg = ParseJson(ReadAsciiFile("pkg:/config/scene.json"))
    for each detail in ["low", "normal", "high"]
        fullPlan = reefDetailFishPlan(cfg, detail, true, true)
        smallPlan = reefDetailFishPlan(cfg, detail, true, true, true, true)
        assertEqual(t, smallPlan.school.count, Int((fullPlan.school.count + 1) / 2), detail + " small day school")
        assertEqual(t, smallPlan.nightSchool.count, Int((fullPlan.nightSchool.count + 1) / 2), detail + " small night school")
        assertEqual(t, smallPlan.lanes.count(), fullPlan.lanes.count(), detail + " preserve lane coverage")
        lions = 0
        for i = 0 to fullPlan.lanes.count() - 1
            oldCount = 0
            newCount = 0
            for each group in fullPlan.lanes[i].groups
                oldCount += group.count
            end for
            for each group in smallPlan.lanes[i].groups
                newCount += group.count
                if group.species = "lionfish" then lions += group.count
            end for
            assertEqual(t, newCount, Int((oldCount + 1) / 2), detail + " halves each lane")
        end for
        assertEqual(t, lions, 1, detail + " retains a permitted lionfish")
    end for
    low = reefDetailFishPlan(cfg, "low", false, false, true, true)
    assertEqual(t, low.school, invalid, "Off wins")
    assertEqual(t, reefDetailFishPlan(cfg, "potato", true, true, true, true).school, invalid, "Potato cannot allocate a school")
end sub
