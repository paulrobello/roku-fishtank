' Three observations in which any probed layer is stalled warrant a rebind.
' Real transform motion takes precedence over a stale interpolator fraction.
function driftGuardLayerStep(previous as dynamic, offsets as object, unchanged as integer, enabled as boolean, state as string) as object
    if not enabled or state = "paused" then return { offsets: invalid, unchanged: 0, restart: false, moving: false }
    if state <> "running" then return { offsets: offsets, unchanged: 0, restart: true, moving: false }
    if previous = invalid or offsets.count() = 0 then return { offsets: offsets, unchanged: 0, restart: false, moving: false }
    if previous.count() <> offsets.count() then return { offsets: offsets, unchanged: 0, restart: false, moving: false }
    moving = true
    for i = 0 to offsets.count() - 1
        if Abs(offsets[i] - previous[i]) <= 0.001 then moving = false
    end for
    if moving then return { offsets: offsets, unchanged: 0, restart: false, moving: true }
    unchanged += 1
    return { offsets: offsets, unchanged: unchanged, restart: unchanged >= 3, moving: false }
end function
