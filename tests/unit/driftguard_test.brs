function driftguardTestSuite() as object
    return {
        name: "driftguard", tests: [
            { name: "safeStates", fn: driftguardTest_safe }
            { name: "motionAndWrap", fn: driftguardTest_motion }
            { name: "recoveryThreshold", fn: driftguardTest_recovery }
        ]
    }
end function

sub driftguardTest_safe(t as object)
    assertEqual(t, driftGuardLayerStep([0, 0], [0, 0], 9, false, "stopped").restart, false, "off stays off")
    assertEqual(t, driftGuardLayerStep([0, 0], [0, 0], 9, true, "paused").restart, false, "pause respected")
    assertEqual(t, driftGuardLayerStep(invalid, [0, 0], 0, true, "running").restart, false, "first sample")
end sub

sub driftguardTest_motion(t as object)
    assertEqual(t, driftGuardLayerStep([0.02, 0.04], [0.022, 0.044], 2, true, "running").unchanged, 0, "slow layered motion")
    assertEqual(t, driftGuardLayerStep([-0.2, -0.4], [0.2, 0.4], 2, true, "running").restart, false, "loop wrap")
    assertEqual(t, driftGuardLayerStep([39.6, 79.2], [40.0, 80.0], 2, true, "running").restart, false, "turnaround")
    assertEqual(t, driftGuardLayerStep([40, 80], [40, 80], 0, true, "running").restart, false, "a single symmetric sample at a turn isn't a stall")
end sub

sub driftguardTest_recovery(t as object)
    previous = [0, 0, 5]
    unchanged = 0
    for each front in [10, 20, 35]
        sample = driftGuardLayerStep(previous, [0, front / 2, front], unchanged, true, "running")
        assertEqual(t, sample.restart, front = 35, "sand movement must not mask stuck backdrop")
        previous = sample.offsets
        unchanged = sample.unchanged
    end for
    assertTrue(t, driftGuardLayerStep(sample.offsets, [2, 20, 38], sample.unchanged, true, "running").moving, "all layers moving clears recovery latch")
    assertTrue(t, driftGuardLayerStep([0, 0, 0], [0, 0, 0], 0, true, "stopped").restart, "stopped recovers")
end sub
