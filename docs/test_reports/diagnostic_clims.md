# Diagnostic color limits, 2026-12-16

Tested on dev/df-radial-profile with local changes over 2a6f83a.
Julia 1.12.6, Plots.jl 1.41.6, headless GR, FFmpeg 8.1.2.

```bash
julia --startup-file=no --compiled-modules=no -O0 scripts/verify_diagnostic_clims.jl
```

The test calls the diagnostic entry point with CLI arguments, captures
standard output and renders temporary synthetic 4 × 2 × 2 PLUTO snapshots.
It uses the existing Plots package and its GIF encoder.

## Environment and first attempt

The first run loaded Plots from a temporary package directory of existing
local sources (JULIA_LOAD_PATH with that directory and @stdlib, GKSwstype=100).
It exited 1 after 36 passes and one error. NixOS could not start the generic
Linux FFmpeg binary shipped with the Julia artifact. For the retry a temporary
Julia depot redirected that artifact to a local wrapper invoking the same
binary through the Nix glibc loader. The default depot and diagnostic GIF
code were left unchanged. A working FFmpeg setup is needed for GIF export.
The retry also checked the first animation frame against a fixed-scale still.

## Checks

- Exercise both option spellings, negative and asymmetric bounds, scientific
  notation, missing or duplicate arguments, bad field counts, nonfinite
  numbers and reversed or equal limits.
- Verify the existing symmetric and min/max automatic policies across all
  supported quantities, including the zero and nonfinite fallbacks. Force
  animations remain unsupported.
- Use density extrema on different slices, a larger off-plane value and
  a stronger third frame excluded by the frame limit. The first two frames
  have individual signed-log maxima of 1 and 2. Expect one common automatic
  range of [-2, 2] or the fixed range [-0.25, 0.75] printed once per output.
- Compare both HTML frame PNGs byte-for-byte with corresponding stills,
  check that manual and automatic stills differ, and check GIF signatures
  and file sizes. No browser playback or decoded GIF pixel comparisons.

No production runs, physical comparisons, or rendering of non-density
quantities were performed. The Mach 1.3 README limits are examples.

## Fixture correction

The second run completed both GIFs but failed 2 of 53 assertions. The
synthetic first and second snapshots both used time 0.5. The nearest-time
selector correctly chose the first for the still, giving [-1, 1] instead
of the expected [-2, 2] and a different PNG from the second frame.
The fixture now gives the first snapshot time 0.25 and the second 0.5
(cs0 = 2, rbhl = 1). No production time selection changed.

## Final result

PASS, 53/53 assertions, exit 0 after the fixture correction. Automatic
and manual PNG, HTML frames and GIF exports all passed in the temporary
environment above. The README example block passed bash -n.
