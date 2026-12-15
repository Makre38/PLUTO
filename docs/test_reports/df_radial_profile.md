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
