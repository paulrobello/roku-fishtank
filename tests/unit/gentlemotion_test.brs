function gentlemotionTestSuite() as object
    return { name: "gentlemotion", tests: [{ name: "dartAndTurn", fn: gentlemotionTest_dartAndTurn }, { name: "archPacing", fn: gentlemotionTest_archPacing }] }
end function

sub gentlemotionTest_dartAndTurn(t as object)
    cfg = brainTest_cfg()
    assertNear(t, brainGentleDartChance(cfg), cfg.dartChance, 0.000001, "old dart odds")
    assertNear(t, brainGentleDartSpeed(cfg), cfg.dartSpeed * 0.8, 0.001, "Auto dart maximum softened 20%")
    assertEqual(t, brainGentleDartSteps(cfg), cfg.dartSteps, "old burst length")
    cfg.gentleMotion = true
    assertNear(t, brainGentleDartChance(cfg), cfg.dartChance * 0.25, 0.000001, "fewer bursts")
    assertTrue(t, brainGentleDartSpeed(cfg) < cfg.dartSpeed, "softened burst")
    assertTrue(t, brainGentleDartTurn(cfg) < cfg.dartTurn, "shallower burst turn")
    assertTrue(t, brainGentleDartSteps(cfg) > cfg.dartSteps, "burst eases over more steps")
    assertNear(t, fishGentleTurnDuration(7, false), fishTurnDuration(7), 0.001, "Auto turning unchanged")
    assertTrue(t, fishGentleTurnDuration(7, true) > fishTurnDuration(7), "Gentle turns take longer")
end sub

sub gentlemotionTest_archPacing(t as object)
    cfg = archTest_cfg()
    base = archPlan(cfg, prngNew(7))
    cfg.gentleMotion = true
    gentle = archPlan(cfg, prngNew(7))
    assertTrue(t, gentle.duration > base.duration, "arch pauses and passes last longer")
end sub
