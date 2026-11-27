function motiondiagTestSuite() as object
    return { name: "motiondiag", tests: [{ name: "buckets", fn: motiondiagTest_buckets }, { name: "p95", fn: motiondiagTest_p95 }, { name: "validation", fn: motiondiagTest_validation }] }
end function

sub motiondiagTest_buckets(t as object)
    summary = motionReportEmpty()
    for each intervalMs in [0, -2, 10, 16, 49, 50, 100, 999]
        motionReportAddInterval(summary, intervalMs)
    end for
    assertEqual(t, summary.intervals, 6, "only positive samples")
    assertEqual(t, summary.longGaps, 3, "long-gap threshold includes 50 ms")
    assertEqual(t, summary.maxIntervalMs, 999, "exact maximum")
    assertEqual(t, summary.buckets[0], 1, "ten millisecond bucket")
    assertEqual(t, summary.buckets[9], 1, "bounded overflow bucket")
end sub

sub motiondiagTest_p95(t as object)
    summary = motionReportEmpty()
    assertEqual(t, motionReportP95(summary), 0, "empty report p95")
    for i = 1 to 19
        motionReportAddInterval(summary, 16)
    end for
    motionReportAddInterval(summary, 76)
    assertEqual(t, motionReportP95(summary), 16, "p95 stays in fixed bucket")
    motionReportAddInterval(summary, 100)
    assertEqual(t, motionReportP95(summary), 100, "p95 upper bound includes long tail")
end sub

sub motiondiagTest_validation(t as object)
    assertEqual(t, motionReportValid(invalid), false, "missing report")
    report = { schema: 1, model: "3810X", os: "16.0.4 / 853", build: "0.2.0016", options: { detail: "normal", fishSchool: "auto", fishPopulation: "auto", fishMotion: "auto", nightMode: "auto", tankLife: {} }, durationMs: 30000, intervals: 1, longGaps: 0, maxIntervalMs: 16, p95IntervalMs: 16 }
    assertEqual(t, motionReportValid(ParseJson(FormatJson(report))), true, "round-trip summary report")
    report.options.detail = invalid
    assertEqual(t, motionReportValid(report), false, "incomplete settings snapshot")
    report.options.detail = "normal"
    report.longGaps = 2
    assertEqual(t, motionReportValid(report), false, "not more gaps than sampled intervals")
    report.longGaps = "no"
    assertEqual(t, motionReportValid(report), false, "invalid metric types")
end sub
