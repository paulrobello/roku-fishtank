# Motion Report

From Reef Tank settings, open **Motion Report**, choose **Record next run**, then
return to the Roku home screen and let the screensaver start automatically, or
use Roku Preview. Leave it running at least 30 seconds after the tank appears.
Return to the report to read the latest completed capture and its settings.
For a School comparison, leave everything else alone and compare Auto, Small,
and Off on the same Roku, using the same launch method and lighting.

The one-shot flag persists until a native run reaches render-ready and
successfully clears the flag. Use **Cancel recording** to clear it before the
run. An early exit after the flag is consumed may leave the previous completed
report in place. Normal runs never allocate a sampler. The browser preview
does not consume the flag or record a report.

The active sampler uses a short-lived SceneGraph interpolator to estimate
animation callback intervals. The report shows actual elapsed time, sample
count, gaps of at least 50 ms, an upper bound for the 95th percentile, and
the longest interval. This is useful for relative comparisons under matching
conditions, not independent evidence of frame presentation or displayed FPS.

The last completed summary is written to `ReefTankDiagnostics/lastMotionReport`.
It includes model, OS, app version, and the launch's preset and animation
options. No coordinates, IDs, timestamps, or recordings of the screen are
stored or automatically transmitted.
