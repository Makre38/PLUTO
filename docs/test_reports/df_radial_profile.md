# Radial DF verification

- 2026-12-15T20:14:33.850, Julia 1.13.4
- Command: `julia --startup-file=no scripts/verify_df_radial_profile.jl --report /tmp/tmp.XGhz2CvhYj/n1.md`
- Synthetic inputs only. No PLUTO evolution, production data or convergence study.
- 4 / 4 scenarios passed.

- PASS — Uniform and spherical density cancel in each shell and the tail
- PASS — Signed contributions on the inner, shared and outer edges, excluding the center
- PASS — Independent direct sums, scaled edges, cell counts and standard DF including tail
- PASS — Binary inputs, time selection, geometry, CLI and output protection

Base 2f4c146 with the numeric CLI under development. All 100 assertions passed.
Absolute tolerance 1e-13 for cancellation, independent integrals and totals.

The shared integration and snapshot changes were also checked against the
existing suites on base 783630a with local edits using Julia 1.13.4.
`julia --startup-file=no scripts/verify_df_resolution.jl --report /tmp/tmp.XGhz2CvhYj/reg1.md`
passed 18/18 scenarios, including the legacy 17-column radial and alpha tests,
input validation, analytic force, snapshot selection and overwrite protection.
No rendering was exercised by these numeric checks.

## Comparison and regression, 2026-12-15

Base b936d83 with plotting changes in progress. Julia 1.13.4.

- `julia --startup-file=no scripts/verify_df_resolution.jl --report /tmp/tmp.XGhz2CvhYj/reg2.md`
  passed 18/18 again after the fixture reuse change.
- `julia --startup-file=no scripts/verify_df_radial_plots.jl` passed 8/8.
  The comparison warns on time differences, rejects mismatched edges and
  conventions, keeps both signs, breaks the line at empty shells and starts
  the cumulative series at zero. The synthetic box includes partial shells.

The default Julia environment could not resolve Plots. An offline temporary
project also failed dependency resolution for Qt6Base_jll. Rendering was
tested separately with Julia 1.12.6 and Plots 1.41.6 using a temporary
package directory pointing to already installed sources. No package was
installed in the default environment.

The plotting CLI succeeded in the temporary environment below. The package
directory is local to verification. Normally use an environment with Plots.

```bash
T=/tmp/tmp.XGhz2CvhYj
export JULIA_LOAD_PATH=$T/local:@stdlib GKSwstype=100
export JULIA_DEPOT_PATH=$T/depot:$HOME/.julia:
julia --startup-file=no --compiled-modules=no -O0 plot_df_radial_profile_3d.jl \
    $T/render/A1.0.dat $T/render/A2.0.dat --output-prefix $T/direct
```

The CLI reported actual log times 0 and 0.009950330853168092 and warned
about the offset. Both 1100 by 650 PNGs were visually checked for shared
colors, legends, log radius and linear signed ordinates. The derivative
plot breaks at empty shells. The cumulative starts at zero. Both switch
to dashed segments where the shell crosses the nearest face.

The first render test with `--compile=min -O0` ended with exit 143 before
a test summary. Retrying in the same temporary package environment with
`julia --startup-file=no --compiled-modules=no -O0 scripts/verify_df_radial_plots.jl --render $T/renderfast`
passed 11/11 including both PNG signatures and refusal to overwrite.
