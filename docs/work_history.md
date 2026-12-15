# Work History

## 2026-06-29 17:52 JST - Session Handoff

- Purpose: diagnose why `sweep_force_plot.jl` was plotting negative drag values for the 3D smooth-sink sweep, and determine whether the sign came from a real upstream force or from the plotting convention.
- Changes made: added `--split-x` support to `sweep_force_plot.jl` so the sweep table and plot can show separate contributions from `x < x_p` and `x > x_p`; added `--flow-dir auto|+x|-x` to label those split curves as geometric regions or upstream/downstream regions without changing the stored column meanings. After inspecting `./runs_fig/sft25_sink25_tau0.01/dimension_loglambda_*.dat`, changed the sweep plotted drag convention from `Fdf = -Fx` to `Fdf = Fx`, including the split-region `Fdf` columns.
- Verification: ran `git diff --check`; loaded `sweep_force_plot.jl` in Julia with `Plots` and `LaTeXStrings` stubbed out because the local Julia environment lacks `LaTeXStrings`; checked CLI parsing for `--split-x` and `--flow-dir`; tested a synthetic 2D split case and confirmed `Fx_all = Fx_x_lt_xp + Fx_x_gt_xp`; checked synthetic split table output after the sign change. Inspected the imported `dimension_loglambda_*.dat` files and found `x < x_p` had positive old-convention `Fdf` in all points, while `x > x_p` dominated with negative old-convention `Fdf`, indicating the previous `Fdf = -Fx` convention was inconsistent with the current `+x` inflow setup.
- Not verified: full PNG generation was not run locally because `LaTeXStrings` is missing; production sweep plots have not yet been regenerated after the `Fdf = Fx` change; `force_from_run.jl`, `force_from_run_3d.jl`, and `plot_3d_diagnostics.jl` still contain the older `Fdf = -Fx` convention or labels and were not changed in this step.
- Incomplete or untouched: project docs such as `docs/current_status.md` and `docs/decisions.md` still mention `Fdf = -Fx`; update them after deciding whether the new `Fdf = Fx` convention should become the durable project-wide convention. The worktree has uncommitted edits to `sweep_force_plot.jl` and this work-history entry.
- Next steps: regenerate the sweep outputs for the sink sweep with `--split-x --flow-dir +x`, confirm the plotted total drag is now positive for the expected wake direction, then propagate the sign convention consistently to one-case force scripts, diagnostic labels, and durable docs if the result is accepted.

## 2026-06-11 21:07 JST - Session Handoff

- Purpose: close the smooth absorbing sink implementation session and record the follow-up PLUTO energy/EOS interpretation before resuming production tests.
- Changes made: implemented and committed the smooth absorbing 3D sink as `e8bd709` (`吸収境界を実装`), leaving `main`, `origin/main`, and `dev/smooth-absorbing-sink` at the same commit. The sink now relaxes density and pressure toward the initial ambient state and all velocity components toward zero with `alpha = (1 - exp(-dt/SINK_TIMESCALE)) * max(0, 1 - r/SINK_RADIUS)^SINK_TAPER_POWER`; `SINK_RHO_FLOOR` and `SINK_VELOCITY_FACTOR` were removed from active 3D generation and `SINK_TAPER_POWER` was added. After implementation, inspected the local PLUTO source to clarify that HD + `EOS = IDEAL` evolves total energy and recovers pressure from `p = (gamma - 1) * (E - kinetic)`.
- Verification: the smooth sink implementation was previously verified with shell syntax checks, `git diff --check`, generated `/tmp` 3D cases, serial PLUTO compile, `./pluto -maxsteps 1`, and sink-boundary log inspection showing nonzero sink cells and reduced speed for a large-radius smoke test. For the energy/EOS question, inspected `/home/nkoba/PLUTO/Src/HD/mappers.c`, `/home/nkoba/PLUTO/Src/Time_Stepping/rk_step.c`, `/home/nkoba/PLUTO/Src/EOS/Ideal/eos.c`, and `/home/nkoba/PLUTO/Src/HD/mod_defs.h`.
- Not verified: no MPI compile/runtime test was run locally; no production 3D failing case has yet been rerun with the smooth sink; no force or wake sensitivity study has been performed.
- Incomplete or untouched: worktree is clean at the time of this handoff. The pressure/internal-energy alert remains unimplemented. The sink is still a primitive-variable relaxation applied through the internal-boundary path, not a conservative accretion/source-term formulation.
- Next steps: run matched no-sink and smooth-sink cases with `r_sink < r_cut`, inspect density, pressure, speed, local Mach, and drag, then vary `SINK_RADIUS`, `SINK_TIMESCALE`, and `SINK_TAPER_POWER`. If pressure/internal-energy failure remains ambiguous, add a dedicated alert for `E - kinetic` or pressure before relying on sink-enabled force results.

## 2026-06-11 14:41 JST - Smooth Absorbing Sink

- Purpose: replace the discontinuous top-hat 3D sink with a smoother absorbing inner region before the next central-failure tests.
- Changes made: created branch `dev/smooth-absorbing-sink`; replaced the legacy sink relaxation to `SINK_RHO_FLOOR` and `SINK_VELOCITY_FACTOR * v_inflow` with a smooth absorbing sink. Inside `SINK_RADIUS`, density and pressure now relax toward the initial ambient values, while all velocity components relax toward zero with `alpha = (1 - exp(-dt/SINK_TIMESCALE)) * max(0, 1 - r/SINK_RADIUS)^SINK_TAPER_POWER`. Removed `SINK_RHO_FLOOR` and `SINK_VELOCITY_FACTOR` from the generated 3D parameter set, added `SINK_TAPER_POWER`, and extended `logs/sink_boundary_3d.rankNNNN.dat` with `max_alpha`, min before/after density and pressure, and max before/after speed.
- Verification: ran `bash -n scripts/prepare_one_case_3d.sh scripts/prepare_mach_sweep_3d.sh scripts/run_one_case_local_3d.sh`; ran `git diff --check`; generated small 3D sink cases under `/tmp`; confirmed generated `pluto.ini` and `run_summary.txt` contain `SINK_TAPER_POWER` and no longer contain `SINK_RHO_FLOOR` or `SINK_VELOCITY_FACTOR`; compiled a generated serial 3D case with `make clean ARCH=Linux.gcc.defs && make ARCH=Linux.gcc.defs`; ran `./pluto -maxsteps 1`; confirmed the sink boundary log is written with the new columns and that a test with `SINK_RADIUS=1.0` records nonzero sink cells and reduced speed after damping.
- Not verified: MPI compilation/runtime behavior was not tested locally; no production 3D no-sink failure has been rerun with the smooth sink; no force or wake-structure sensitivity study has been performed yet.
- Next steps: run matched no-sink and smooth-sink cases with `r_sink < r_cut`, inspect density, pressure, speed, local Mach, and drag, then vary `SINK_RADIUS`, `SINK_TIMESCALE`, and `SINK_TAPER_POWER` before interpreting sink-enabled force results physically.

## 2026-06-10 19:38 JST - Session Handoff

- Purpose: make PLUTO runtime/debug logs easier to find under each case directory and pause before redesigning the central sink model.
- Changes made: moved 3D runtime diagnostic `.dat` output paths from the case-directory root into `logs/`; changed `run_stage_3d.log` to `logs/run_stage_3d.log`; made 3D case generation and the local 3D runner create `case_dir/logs/`; added `logs/sink_boundary_3d.rankNNNN.dat` output whenever `UserDefBoundary(..., side == 0)` is called, including `step`, `time`, `dt`, sink parameters, and the number of cells inside the sink radius on that rank; documented the new log paths in `README.md`.
- Verification: ran shell syntax checks with `bash -n scripts/run_one_case_local_3d.sh scripts/prepare_one_case_3d.sh scripts/prepare_mach_sweep_3d.sh`; generated a small 3D test case under `/tmp/pluto_log_check` and confirmed `logs/` exists and copied `init.c` writes to `logs/...`; compiled that generated case locally with `make clean ARCH=Linux.gcc.defs && make ARCH=Linux.gcc.defs`; ran `./pluto -maxsteps 1` and confirmed `logs/sink_boundary_3d.rank0000.dat` is written, showing that `side == 0` is being reached in the serial test; temporarily raised `CS_ALERT_THRESHOLD` in the `/tmp` test case and confirmed `logs/diagnostics_cs_alert_3d.rank0000.dat` is written; ran `git diff --check`.
- Not verified: MPI compilation and MPI runtime behavior were not tested because `mpicc` is not available locally; the new log paths have not yet been verified on the remote Slurm system; `MACH_ALERT` was not separately forced in the smoke test, though its path change mirrors `CS_ALERT`.
- Incomplete or untouched: the worktree remains intentionally dirty with the current log-path/debug changes plus the pre-existing `docs/work_history.md` update; the physical sink formulation has not been changed yet; no pressure/internal-energy alert was added in this session.
- Sink redesign note: the current top-hat sink can create a discontinuity at `r_sink` because it directly relaxes density, velocity, and pressure inside the radius. The next proposed model is a smooth absorbing radial-velocity sponge: decompose velocity into radial and tangential components around the perturber, damp only the radial component with `v_r^(n+1) = (1 - alpha(r)) v_r^n`, then reconstruct `v = v_t + v_r^(n+1) e_r`. Use a smooth taper such as `q = max(0, 1 - r/r_sink)` and `alpha(r) = alpha0 q^p`, so `alpha(r_sink) = 0`; compute `alpha0 = 1 - exp(-dt/tau_sink)` to reduce timestep dependence. Start with an inflow-only option that damps only inward radial motion (`v_r < 0`) and leaves density and pressure unchanged.
- Recommended next steps: implement the radial-velocity sponge as a selectable sink mode rather than overwriting the legacy top-hat behavior; add parameters such as `SINK_MODE`, `SINK_TAPER_POWER`, and `SINK_INFLOW_ONLY` while reusing `SINK_RADIUS` and `SINK_TIMESCALE`; extend `logs/sink_boundary_3d.rankNNNN.dat` with `max_alpha`, `max_abs_vr_before`, and `max_abs_vr_after`; run matched no-sink, legacy top-hat, and radial-sponge cases at fixed Mach, `RSOFT_FRAC`, and resolution; inspect density, pressure, speed, local Mach, and force sensitivity before treating sink results as physical.

## 2026-06-09 21:13 JST - Session Handoff

- Purpose: pause the 3D central-sink investigation after finding that the original sink test was not actually exercising `UserDefBoundary(..., side == 0)` and after a corrected sink run exposed a likely sink-boundary instability.
- Changes made: inspected PLUTO's internal-boundary handling and found that `side == 0` is called only when `INTERNAL_BOUNDARY == YES`; added `INTERNAL_BOUNDARY YES` to `definitions_3d.h`; temporarily added a lightweight `log_sink` / `log_sink.rankNNNN` debug write at the start of `ApplyCentralSink()` to confirm sink calls; checked PLUTO documentation at `$PLUTO_DIR/Doc/userguide.pdf`, Section 5.3.1, for the `INTERNAL_BOUNDARY` / `side == 0` behavior; added a small throwaway `runs_logs/calcr.jl` helper to compute radii from manually supplied coordinates.
- Findings: before enabling `INTERNAL_BOUNDARY`, no `log_sink` file appeared, so the sink was not being called even when sink parameters were present in `pluto.ini`; after enabling the internal boundary, image output showed the sink region density being reset to the requested value, confirming the sink was active; however, PLUTO logs in `runs_logs/pluto.0.log` still show nonphysical states near `r_sink = 1.0`, with the first inspected bad coordinate around `r = 1.18` and other reported radii roughly `0.99` to `1.3`.
- Interpretation: the no-sink failure remains consistent with gas entering the deep potential, accelerating, losing effective pressure/internal energy support, and driving local sound speed toward zero; the active top-hat sink appears to introduce a new problem at or just outside the sink boundary, likely because the region inside `r_sink` is forced to low-density/ambient-like values while the exterior flow remains gravitationally compressed and accelerated. This can create a pressure/velocity/density discontinuity or rarefaction/shock structure near `r_sink`.
- Verification: confirmed by user inspection that the active sink sets density inside the chosen radius to `1`; computed one representative bad-coordinate radius as `1.1814688770957955`; no compile, full rerun, or automated plot generation was performed in this handoff step.
- Not verified: whether the instability disappears with a smaller `r_sink`, a smoother sink taper, a pressure/sound-speed floor, or a conservative sink formulation; whether modifying primitive variables directly is causing stage-to-stage inconsistency in RK2; whether `FLAG_INTERNAL_BOUNDARY` should be used to exclude the sink interior from updates rather than simply modifying primitive variables.
- Incomplete or untouched: docs/current status and next-actions were not updated for the revised conclusion; the temporary `log_sink` debug write may still exist in `init_3d.c` depending on the branch state used for the next run; `runs_logs/` appears untracked/ignored and should be treated as scratch evidence rather than durable project state.
- Next steps: decide the physical inner-boundary model before more implementation. The most plausible next experiment is a smooth absorbing sponge with a taper that goes to zero at `r_sink`, plus pressure/internal-energy or sound-speed flooring so the sink does not create a low-pressure hole. Compare against smaller `r_sink` values closer to `rsoft`, and consider applying the sink to conservative variables or adding `FLAG_INTERNAL_BOUNDARY` if the region should behave more like an absorbing inner boundary than an actively evolved fluid region.

## 2026-06-08 22:06 JST - CFL Collapse Investigation Summary

- Purpose: summarize the recent 3D numerical-failure investigation where a run stops after the maximum local Mach number diverges near the potential center.
- Changes made: added runtime diagnostics for low sound speed (`CS_ALERT_THRESHOLD`, `CS_ALERT_EVERY_STEPS`) and high local Mach number (`MACH_ALERT_THRESHOLD`, `MACH_ALERT_EVERY_STEPS`); made Mach alerts write rank-specific files with the local cell position, `rho`, `prs`, `cs`, velocity components, speed, and Mach; added Slurm run-stage logging through `run_stage_3d.log`; added `MPI_LAUNCHER=mpirun|srun` support and found that `MPI_LAUNCHER=srun` is needed on the tested Slurm environment; kept 3D plotting overlays hidden by default so the potential-center region can be inspected without the origin marker or softening/cutoff circles.
- Findings: in a failing no-sink run, no `CS_ALERT` was produced before the stop, but the PLUTO log showed local Mach values growing from order unity to extremely large values and then `inf`; the final MPI messages look like consequences of `MPI_Abort`, not the primary cause. Follow-up plots around the failure showed that for `gamma = 1.6666`, pressure becomes extremely small near the origin. Near-isothermal settings such as `gamma = 1.00001` did not show the same failure mode in the tested case.
- Interpretation: the most likely immediate path is local pressure/internal-energy depletion near the potential center, which drives `c_s = sqrt(gamma * p / rho)` downward and can make the local Mach number diverge. The difference between `gamma = 1.6666` and near-isothermal `gamma` suggests the failure is tied to the ideal-gas energy evolution rather than only to the Mach diagnostic itself.
- Verification: local serial compile passed after the PLUTO API and `gnu17` fixes; local diagnostic smoke tests confirmed `CS_ALERT` and `MACH_ALERT` output paths; shell syntax and fake-submit checks covered the Slurm wrapper changes; the remote run using `MPI_LAUNCHER=srun` compiled and launched; Julia diagnostic scripts loaded locally after the overlay change, and `--show-overlays` CLI parsing was checked.
- Not verified: the pressure/internal-energy depletion mechanism has not yet been captured by a dedicated pressure alert; MPI alert aggregation is still rank-local rather than a single global reduction; no physical fix has been selected; sink-enabled runs have not been used to interpret the failure.
- Next steps: add a pressure or internal-energy alert that logs the first cells where `prs` or `E - kinetic` falls below a chosen threshold; rerun the no-sink failing case with `MACH_ALERT_THRESHOLD` low enough to catch the onset; compare `gamma = 1.6666`, near-isothermal `gamma`, and any true isothermal PLUTO setup under otherwise identical conditions; inspect whether the pressure loss begins inside `rsoft`, near a boundary of the softened potential, or along a shock/rarefaction structure.

## 2026-06-08 16:25 JST - Max Mach Alert Diagnostic

- Purpose: extend the CFL-collapse diagnostics after a no-`CS_ALERT` failure showed Mach diverging to infinity while the sound-speed threshold was not crossed.
- Changes made: added 3D PLUTO user parameters `MACH_ALERT_THRESHOLD` and `MACH_ALERT_EVERY_STEPS`; updated `Analysis()` to track the maximum local Mach number and log the cell location plus local `rho`, `prs`, `cs`, velocity, and speed when the threshold is exceeded; wrote Mach alerts to rank-specific files named `diagnostics_mach_alert_3d.rankNNNN.dat` to avoid MPI write collisions; threaded the new parameters through one-case and sweep 3D generation; documented the diagnostic in `README.md`.
- Verification: local shell syntax, generated-parameter checks, serial PLUTO compile, and a forced low-threshold smoke run were performed after the change.
- Next steps: rerun the failing Mach 0.1 no-sink case with `MACH_ALERT_THRESHOLD=10.0` or lower and inspect the first `MACH_ALERT` rank file.

## 2026-06-08 15:48 JST - Slurm Run Stage Logging

- Purpose: make failed 3D Slurm jobs distinguish compile failures from MPI launch/runtime failures, and allow switching the MPI launcher on clusters where `srun` is required.
- Changes made: added stage markers to `scripts/run_one_case_local_3d.sh` before and after `make clean`, `make`, and PLUTO execution; wrote the same markers to `run_stage_3d.log` in the case directory; logged the last completed stage in the exit trap; added `MPI_LAUNCHER=mpirun|srun` support; resolved case paths to absolute paths in `scripts/submit_one_case_slurm_3d.sh`; passed `MPI_LAUNCHER` through the Slurm `--wrap` command; documented `MPI_LAUNCHER=srun` usage in `README.md`.
- Verification: shell syntax and fake-submit checks were run locally. Real Slurm execution and MPI launch behavior must be verified on the remote cluster.
- Next steps: resubmit the failing case with `MPI_TASKS=16 MPI_LAUNCHER=srun`; inspect both Slurm stdout/stderr and the case-local `run_stage_3d.log` if it fails again.

## 2026-06-08 14:23 JST - Sound-Speed Alert Diagnostic

- Purpose: add a first runtime diagnostic for the CFL-collapse investigation that works without enabling the central sink, focused specifically on detecting whether the local sound speed becomes abnormally small.
- Changes made: added 3D PLUTO user parameters `CS_ALERT_THRESHOLD` and `CS_ALERT_EVERY_STEPS`; enabled per-step `Analysis()` calls in generated 3D cases; implemented a `DOM_LOOP` scan in `Analysis()` that finds the minimum local sound speed from `sqrt(gamma * prs / rho)` for ideal-gas runs, treats non-positive `rho` or `prs` as invalid states, and logs the location plus local `rho`, `prs`, velocity, speed, and Mach number when the threshold is crossed; documented the diagnostic in `README.md`.
- Verification: ran `bash -n scripts/prepare_one_case_3d.sh scripts/prepare_mach_sweep_3d.sh`; generated a no-sink 3D case with `CS_ALERT_THRESHOLD=1.0e-6` and confirmed `pluto.ini` contains `analysis -1.0 1`, `SINK_RADIUS=0.0`, and the alert parameters; compiled that case with `make clean ARCH=Linux.gcc.defs && make ARCH=Linux.gcc.defs`; generated a tiny no-sink case with `CS_ALERT_THRESHOLD=2.0`, ran `./pluto -maxsteps 1`, and confirmed `CS_ALERT` lines are printed and `diagnostics_cs_alert_3d.dat` is written; ran the default-threshold no-sink case for `-maxsteps 1` and confirmed no alert file is created.
- Not verified: MPI behavior is not reduced to a single global minimum yet; `mpicc` is not available locally, so MPI compile and MPI alert logging were not tested; no failing production run has been rerun with the diagnostic.
- Next steps: run a failing no-sink 3D case with this diagnostic enabled, inspect the first `CS_ALERT` location and local `rho`/`prs`, and then add complementary max-speed or max-Mach diagnostics if the sound speed does not explain the failure.

## 2026-06-08 13:20 JST - Compile Fix

- Purpose: move the uncommitted configurable 3D sink velocity work onto `dev/3d-sink-velocity-factor` and verify that a generated 3D sink case compiles against the local PLUTO install.
- Changes made: fixed `ApplyCentralSink()` coordinate access from `grid[IDIR].x[i]`-style indexing to the PLUTO 4.4 `Grid *` API, `grid->x[IDIR][i]`; updated `local_make` to replace strict `-std=c17` with `-std=gnu17` so PLUTO's `drand48()`/`srand48()` usage is declared on the local glibc toolchain.
- Verification: regenerated a temporary 3D sink case at `runs_3d_timetest/mach0.500_mp1.000_ll0.100_rbhl1.0_3d_sink0.05_tau0.01`; ran `make clean ARCH=Linux.gcc.defs && make ARCH=Linux.gcc.defs` in that case; serial PLUTO compile completed successfully.
- Not verified: MPI compile was not run because `mpicc` was not found in the local environment; the generated `pluto` executable was not launched, so no simulation output or diagnostics were produced.
- Next steps: run the same generated-case compile with `ARCH=Linux.mpicc.defs` on an MPI-capable environment; then compare no-sink, `SINK_VELOCITY_FACTOR=1.0`, and `SINK_VELOCITY_FACTOR=0.0` runs at fixed Mach, `RSOFT_FRAC`, and resolution.

## 2026-05-28 18:33 JST - Session Handoff

- Purpose: make the 3D central sink velocity target configurable so sink runs can test both the previous ambient-inflow sponge behavior and a perturber-frame rest sink.
- Changes made: added the 3D PLUTO user parameter `SINK_VELOCITY_FACTOR`; increased `USER_DEF_PARAMETERS` from 12 to 13; changed `ApplyCentralSink()` so the sink-region target x-velocity is `SINK_VELOCITY_FACTOR * Mach * cs0` while the transverse target velocities remain zero; threaded `SINK_VELOCITY_FACTOR` through `scripts/prepare_one_case_3d.sh` and `scripts/prepare_mach_sweep_3d.sh`; wrote the value to generated `pluto.ini` and `run_summary.txt`; documented `SINK_VELOCITY_FACTOR=0.0` as the way to relax sink velocity toward rest while preserving `1.0` as the default old behavior.
- Verification: ran `bash -n scripts/prepare_one_case_3d.sh scripts/prepare_mach_sweep_3d.sh`; generated a temporary one-case 3D run with `SINK_VELOCITY_FACTOR=0.0` and confirmed `pluto.ini` and `run_summary.txt` include the value; generated a temporary one-Mach 3D sweep with `SINK_VELOCITY_FACTOR=0.25` and confirmed the generated case receives the value and the manifest is written; ran `git diff --check`.
- Not verified: PLUTO C compilation was not run because no local PLUTO source tree is installed yet; no remote compile or simulation was launched; no force, density, speed, or local-Mach diagnostics were generated for the new velocity-factor sink variants.
- Incomplete or untouched: the earlier likely const-correctness compile issue in `ApplyCentralSink(const Data *d, Grid *grid)` remains unresolved; the sink still modifies primitive variables directly rather than using a conservative source-term or mass-removal accounting path; no spatial taper has been added at `SINK_RADIUS`, so the sink is still top-hat in space.
- Next steps: install or copy a PLUTO source tree locally and compile a generated 3D case to catch `init.c`/PLUTO API errors quickly; compare no-sink, `SINK_VELOCITY_FACTOR=1.0`, and `SINK_VELOCITY_FACTOR=0.0` runs at fixed Mach, `RSOFT_FRAC`, and resolution; inspect density, speed, and local-Mach diagnostics before using any sink result in force interpretation.

## 2026-05-27 23:22 JST - Session Handoff

- Purpose: resume the 3D numerical-failure investigation around the potential center and add a first implementation path for sink-like gas removal near the perturber.
- Changes made: added a `3D low-density hole` next-action item for a sink-like gas removal region near the potential center; added 3D PLUTO parameters `SINK_RADIUS`, `SINK_TIMESCALE`, and `SINK_RHO_FLOOR`; implemented a central sink sponge in `init_3d.c` through `UserDefBoundary(..., side == 0)`; the sink is disabled by default with `SINK_RADIUS=0.0`; when enabled, cells inside `SINK_RADIUS` relax density toward `SINK_RHO_FLOOR`, velocity toward the ambient inflow, and pressure toward `rho * cs0^2 / gamma`; threaded the sink parameters through `scripts/prepare_one_case_3d.sh` and `scripts/prepare_mach_sweep_3d.sh`; added sink suffixes to generated 3D case and manifest names when the sink is enabled; documented the basic 3D sink usage in `README.md`.
- Verification: ran `bash -n scripts/prepare_one_case_3d.sh scripts/prepare_mach_sweep_3d.sh`; generated a temporary 3D case with `SINK_RADIUS=0.05`, `SINK_TIMESCALE=0.01`, and `SINK_RHO_FLOOR=1.0e-6` and confirmed the case name, `pluto.ini`, and `run_summary.txt` include the sink settings; generated a default 3D case and confirmed the old no-sink case name is preserved; generated a one-Mach 3D sweep with sink enabled and confirmed the manifest and case names include sink suffixes; ran `git diff --check`.
- Not verified: PLUTO C compilation was not run because a local PLUTO source tree with `pluto.h` was not found during this session; no real 3D simulation was launched; no force, density, speed, or local-Mach diagnostic output was generated from the new sink runs.
- Incomplete or untouched: the sink has not yet been calibrated physically; no sink-radius or sink-timescale sensitivity study has been run; no mass-removal diagnostic or accretion-rate log was added; the implementation currently modifies primitive variables in the sink region rather than using a conservative source-term accounting path; true isothermal EOS support remains unimplemented; pre-existing uncommitted local-Mach diagnostic changes in `plot_3d_diagnostics.jl`, `README.md`, `scripts/prepare_one_case.sh`, and `scripts/prepare_one_case_3d.sh` remain part of the dirty worktree.
- Next steps: compile a generated 3D sink case on the PLUTO-capable machine; start with `SINK_RADIUS` comparable to or smaller than `rsoft` and compare against no-sink runs at the same Mach, `RSOFT_FRAC`, and resolution; inspect density, speed, and local-Mach animations to see whether the central runaway and CFL collapse are suppressed; measure sensitivity of drag to `SINK_RADIUS`, `SINK_TIMESCALE`, and `SINK_RHO_FLOOR` before treating sink results as physical.

## 2026-05-20 18:06 JST - Session Handoff

- Purpose: add a visual diagnostic path for 3D PLUTO runs so density-field failures, softening-length effects, and force-contribution structure can be inspected by eye.
- Changes made: added `plot_3d_diagnostics.jl`; it reads 3D PLUTO `double` output, selects the snapshot nearest a target `log_lambda`, plots `z = x3p` and `y = x2p` slices, uses signed-log fractional density perturbation `sign(delta) * log10(1 + abs(delta))`, overlays `rsoft` and `rcut = rbhl`, and supports `--quantity density|dfx|dfy|dfdf`; added density animation output through an HTML player plus PNG frames by default; documented the new script in `README.md`.
- Verification: loaded the new Julia script enough to confirm CLI parsing; generated synthetic 3D PLUTO-like output under `/tmp`; produced density, `dfx`, `dfy`, and `dfdf` PNG diagnostics from the synthetic data; produced an HTML density animation with PNG frames; visually checked generated density and force-contribution plots.
- Not verified: not yet run on real remote 3D PLUTO output in this local session; GIF animation output was not verified because the local NixOS environment could not execute the Julia/Plots ffmpeg artifact.
- Incomplete or untouched: animation currently supports density only; force-contribution animation is intentionally left for later; no common reader module was extracted from the existing Julia scripts; no analytic linear-density comparison was added.
- Next steps: run `plot_3d_diagnostics.jl` on remote 3D cases with different `RSOFT_FRAC` values, compare density slices and `dfdf` maps at the same target `log_lambda`, and add radial cumulative force diagnostics if the visual differences do not localize the softening sensitivity.

## 2026-05-07 19:38 JST - Session Handoff

- Purpose: reorganize scattered project logs into a human-readable `docs/` structure, improve runtime log tails, and add a 3D sweep submission mode with bounded concurrency.
- Changes made: consolidated old loose notes into `docs/current_status.md`, `docs/next_actions.md`, `docs/decisions.md`, `docs/work_history.md`, and `docs/archive/initial_setup_log.md`; removed superseded `log.md`, `change_log.md`, `problem.md`, and absorbed the untracked `todo.md` content; updated 2D and 3D local runners to print `end`, `elapsed_sec`, and `exit_status` via an `EXIT` trap; added `scripts/submit_sweep_windowed_3d.sh`; documented the 3D windowed submission workflow in `README.md`.
- Verification: checked shell syntax with `bash -n` for the changed runner scripts and the new windowed submitter; used fake `/tmp` cases to confirm runtime log tail output for success and failure paths; used a fake `sbatch` to confirm `MAX_CONCURRENT_JOBS` dependency windows and `MAX_TOTAL_TASKS / MPI_TASKS` concurrency calculation.
- Not verified: no real PLUTO run was launched; no real Slurm job was submitted; no Julia analysis or plotting was run.
- Incomplete or untouched: only the 3D windowed sweep submitter was added; no 2D equivalent was created; existing strict serial and batch submit scripts were left unchanged.
- Next steps: use `MPI_TASKS=8 MAX_CONCURRENT_JOBS=4` or `MPI_TASKS=8 MAX_TOTAL_TASKS=32` for a small 3D sweep trial, then inspect `slurm-*.out` tails for elapsed time and compare throughput before scaling up.

## 2026-05-07

### Topic

Documentation log restructuring.

### What changed

- Consolidated loose project notes into a `docs/` structure:
  - `current_status.md`
  - `next_actions.md`
  - `decisions.md`
  - `work_history.md`
  - `archive/initial_setup_log.md`
- Kept `README.md` as the command-level workflow entry point.
- Preserved useful uncommitted note content by folding it into the new documents.

## 2026-04-29

### Topic

3D force post-processing and sweep aggregation updates.

### Why this was done

The `dev/3d-mpi` branch already contained a 3D PLUTO workflow, and a remote one-case 3D run was confirmed to complete and produce force output.

The next need was to make the Julia post-processing usable for both existing 2D runs and new 3D runs without splitting the workflow into unrelated scripts.

The desired sign convention for plotted drag was also fixed:

- `Fdf = -Fx`
- this makes the drag quantity positive when the gas force is in the expected backward direction, i.e. `Fx < 0`

### What changed

- `force_from_run.jl` was updated to support both 2D and 3D one-case force calculations.
- The script now keeps loaded density as a 3D array internally.
- For 2D runs, it still computes force from the `z = 1` slice using the existing 2D area-element definition.
- For 3D runs, it computes `Fx`, `Fy`, and `Fz` using the full 3D volume element:
  - `dx * dy * dz`
- The one-case force script now accepts:
  - `--dimension auto`
  - `--dimension 2`
  - `--dimension 3`
- With `auto`, dimension is inferred from `run_summary.txt` when possible, otherwise from `nz`.
- `x3p` is read from `run_summary.txt` when available and defaults to `0.0`.
- `sweep_force_plot.jl` was updated to aggregate both 2D and 3D force results.
- The sweep script now supports:
  - `--dimension auto|2|3`
  - `--force-mode auto|axisym|2d|3d`
- The default `auto` mode keeps the old behavior for 2D-style runs by using the existing axisymmetric reconstruction.
- For 3D runs, `auto` uses the true 3D volume integral.
- A pure `2d` mode was added for the old area-element calculation when needed.
- The sweep output table now records:
  - `dimension`
  - `force_mode`
  - `Fz`
  - `Fdf_raw`
  - `Fdf_norm`
- `Fdf_raw` is now computed as `-Fx` in the sweep output.
- Non-case directories under a runs directory, such as `manifests/`, are skipped by requiring either `run_summary.txt` or `pluto.ini`.

### Verification

- See `docs/current_status.md` for the current verification summary.

### Remaining work

- Full PNG generation was not verified locally because the local Julia environment is missing `Plots`.
- Remote verification of updated 3D sweep plotting should be done after the running jobs finish.
- `animate_density.jl` still visualizes a 2D slice and has not yet been updated into a mature 3D visualization workflow.
- The old `force_from_run_3d.jl` still exists; it can remain as a simple cross-check.
- The physical choice of inner cutoff remains `rcut = rbhl`; sensitivity to this choice is still an open analysis item.
- The Ostriker comparison remains meaningful primarily for the true 3D workflow.

## 2026-04-20

### Topic

Initial 3D Cartesian workflow added alongside the existing 2D setup.

### Why this was done

The current 2D workflow is useful for setup and debugging, but it cannot fully answer whether drag behavior and wake structure are biased by dimensional reduction.

The immediate need was to launch small 3D smoke tests with the same overall physical picture:

- uniform inflow
- softened point-mass potential
- post-processed drag estimate

This first 3D step was intentionally static-grid and lightweight, without AMR.

### What changed

- Added `definitions_3d.h` and `init_3d.c` for a 3D Cartesian PLUTO problem with:
  - inflow at `X1-beg`
  - outflow elsewhere
  - softened point-mass gravity in all three directions
- Added `_3d` workflow scripts under `scripts/`:
  - `prepare_one_case_3d.sh`
  - `prepare_mach_sweep_3d.sh`
  - `run_one_case_local_3d.sh`
  - `submit_one_case_slurm_3d.sh`
  - `submit_sweep_serial_3d.sh`
  - `submit_sweep_batches_3d.sh`
- The 3D case generator now writes:
  - a separate `runs_3d/` case tree by default
  - a cubic cross-stream box with `y` and `z` spans matched
  - `run_summary.txt` entries for `nz`, `zmin`, `zmax`, and `x3p`
- Added `force_from_run_3d.jl` to compute `Fx` from a true 3D volume integral.
- Updated `README.md` with the 3D script names and a minimal smoke-test example.

## 2026-04-16

### Topic

Updates to `animate_density.jl` to overlay log-density contour lines on density snapshot plots.

### Why this was done

The density animation already showed the spatial structure of `log10 rho` as a heatmap, but color alone made subtle shape changes and wake geometry harder to read.

### What changed

- `animate_density.jl` now computes a shared set of contour levels from the global minimum and maximum of `log10 rho` across all snapshots.
- Each animation frame still draws the existing `log10 rho` heatmap and now overlays contour lines of the same field using `contour!`.
- Contour drawing parameters were added near the top of the script:
  - whether contour drawing is enabled
  - number of contour levels
  - contour color
  - contour line width
- Contour levels are fixed across the animation so each contour has the same meaning frame to frame.

### Verification

- The updated script loaded in Julia with the final `main()` call suppressed.
- A manual user check reported that the updated plotting behavior appeared to work.

## 2026-04-09

### Topic

Updates to `sweep_force_plot.jl` for multi-target force comparison and cleaner plotting output.

### Why this was done

The previous plotting script handled only one target `log Lambda` value at a time and wrote a single summary table and plot.

The workflow needed multiple `log Lambda` series on one figure and a provisional comparison against the Ostriker (1999) drag formula.

### What changed

- `sweep_force_plot.jl` now supports a default internal list of target `log Lambda` values.
- The script still supports the previous single-target mode when a numeric `log Lambda` is given on the command line.
- Output changed to:
  - one combined PNG with multiple `log Lambda` series overplotted
  - one `.dat` file per target `log Lambda`
- Drag sign convention in plot output was adjusted so plotted drag appears positive for the expected backward force.
- Plot legends now use `LaTeXStrings`.
- Plotted drag is normalized to:
  - `F_df / (4 pi rho0 (G M_p)^2 / cs0^2)`
- Output tables now store:
  - raw drag value
  - normalized drag value
  - normalization factor
- A plotting hook for an Ostriker (1999) model curve was added, with options for:
  - enabling or disabling the model overlay
  - fixed model `log Lambda`
  - Mach-number ranges that avoid the singular behavior near `Mach = 1`
  - sampling density for the theoretical curve
- The theoretical formula itself was intentionally left as a placeholder at that stage.

### Notes

- The comparison to Ostriker (1999) should be treated as provisional for 2D simulations.
- Matching the plotting normalization and model overlay machinery remains useful for later 3D runs.

## 2026-04-04

### Topic

Script layout reorganization for case preparation and execution workflow.

### Why this was done

The previous shell-script layout had become difficult to understand and operate, especially on a remote machine.

Main issues:

- generation scripts and Slurm submission flow were mixed together
- file names did not clearly indicate whether they handled one case or a sweep
- generated helper scripts under `runs/` made the execution path harder to follow
- local execution flow and Slurm-specific flow were mixed in a way that was difficult to inspect during testing

The immediate goal was infrastructure cleanup before further physics debugging.

### What changed

- The shell workflow was reorganized under `scripts/`.
- Old top-level scripts were removed:
  - `prepare_run.sh`
  - `sweep_mach.sh`
  - `run_all.sh`
  - `job.sh`
- Slurm submission now uses `sbatch --wrap` instead of copying a per-case `job.sh`.
- Sweep case lists are stored as manifest files under `runs/manifests/`.
- `README.md` was added to document script roles and typical command sequences.

### Follow-up ideas recorded at the time

- Investigate the origin of the upstream low-density hole near the potential center.
- Compare EOS choices.
- Consider using the Julia REPL for repeated calls to `animate_density.jl` if compilation time becomes important.
- Investigate whether small random perturbations can reduce realization-specific vortex-street imprint in high-Mach runs.

## 2026-09-29 - Fdf Sign Convention Unification

- Purpose: make drag positive when the force on the perturber points along the ambient gas velocity relative to it. For the configured positive-Mach, +x inflow, this means `Fdf = Fx`.
- Changes made: created `fix/fdf-sign-convention`; changed both one-case force scripts to print `Fdf = Fx`; changed the 3D diagnostic `dfdf` values and label to `dFdf = dFx`; documented the convention in README, current status, and decisions. Sweep force values already used this convention; comments now clarify that `--flow-dir` changes region labels only.
- Verification: `julia --startup-file=no /tmp/pluto_fdf_sign_check.jl` passed all 97 assertions using synthetic 2D/3D PLUTO output (downstream excess, upstream excess, mixed excesses, and uniform density). Checked actual one-case CLI output, sweep 2D/3D and axisymmetric calculations, normalized values, split contributions and generated tables, and agreement between summed diagnostic contributions and the force integral. Plotting imports and entry points were excluded from the numerical module checks. `git diff --check` passed.
- Plot verification: ran `plot_3d_diagnostics.jl` with `--quantity dfdf` on a synthetic 3D case using actual Plots (`GKSwstype=100`, `--compiled-modules=no`). Generated `/tmp/pluto_fdf_sign_fUsfuw/dfdf.png` and visually confirmed negative upstream and positive downstream contributions and the `dFdf = dFx per cell (+x flow)` label.
- Not verified: full sweep PNG generation remains unverified because `LaTeXStrings` is unavailable in the local Julia environment; production outputs have not been regenerated. No PLUTO simulation or MPI run was needed for this post-processing change.
- Incomplete or untouched: changes are uncommitted on the new branch. Sink physics, force integration kernels, inner cutoffs, and historical log entries are unchanged. Old outputs retain their original signs.
- Next steps: review the diff and regenerate desired production outputs with the unified convention. Investigate sink effects on density and momentum separately.

## 2026-09-29 - Final Research Goal Clarification

- Purpose: record the user-confirmed final goal beyond the current uniform-flow DF comparison.
- Changes made: updated `docs/current_status.md` to identify uniform-velocity, uniform-density flow and analytical DF comparison as the current validation stage. Documented the final goal of introducing a velocity gradient perpendicular to the flow and calculating both flow-direction DF and the gravitational force along the gradient direction. Added the research stages to `docs/next_actions.md`, using `v_gas = v_x(y) e_x` and force components `Fx`, `Fy` as an example without fixing the velocity profile.
- Verification: reviewed the documentation against the confirmed scope and ran `git diff --check`. No code tests or simulations were run for this documentation-only update.
- Incomplete or untouched: the velocity-gradient flow remains unimplemented; its profile and strength remain undecided. This documentation update is uncommitted on `fix/fdf-sign-convention`; the preceding sign-convention changes are committed as `dcb8070`.
- Next steps: continue uniform-flow validation and assess sink sensitivity before specifying and implementing the velocity-gradient cases.

## 2026-10-01 - No-Sink Variable-Softening Benchmark

- Purpose: implement the user-provided `docs/additional_task.md` benchmark for a non-accreting softened perturber, testing whether stronger inner regularization can stabilize the uniform-flow calculation while preserving the outer wake and gravitational drag.
- Branch: `dev/no-sink-variable-softening`, created from `7ffe0d7`. The task document was already untracked and was read without modification.
- Changes made: added generator-level `A_SOFT = r_B/r_soft`, corrected 3D `r_BHL` to `M_p/[CS0^2(1+Mach^2)]`, preserved legacy `RSOFT_FRAC` behavior at `CS0=1`, rejected ambiguous/invalid softening inputs, and recorded Bondi/BHL/softening scales, actual resolution and all six boundary-distance ratios. Added configurable heuristic warnings (`MIN_CELLS_PER_RSOFT=2`, `MIN_BOUNDARY_OVER_RSOFT=4`) while retaining cell-count limits. A_SOFT case directories refuse overwrites; names include A_SOFT and non-unit CS0. Updated the Mach sweep to forward only the selected softening interface. Added `prepare_softening_sweep_3d.sh` with exploratory `A_SOFT_VALUES="10 3 1 0.3 0.1"`, matched common settings and forced `SINK_RADIUS=0`.
- Analysis: added `force_radial_profile_3d.jl`, using one radial-binning pass and outside-in sums for point and Plummer-softened kernels. Output contains cutoff ratios, all three cumulative force components for each kernel, and shell contributions. The CLI supports nearest target log Lambda or exact snapshot selection, automatic linear bins or explicit cutoffs, and an output path. Existing one-case/sweep force semantics, PLUTO gravity, and the optional sink implementation were unchanged.
- Verification: `bash -n scripts/prepare_one_case_3d.sh scripts/prepare_mach_sweep_3d.sh scripts/prepare_softening_sweep_3d.sh` passed; `python3 tests/test_softening_generation.py -v` passed all 9 tests; `julia --startup-file=no tests/test_force_radial_profile_3d.jl` passed all 69 assertions; `git diff --check` passed. Tests cover arbitrary CS0 and all derived quantities, default scales/names, A_SOFT/RSOFT_FRAC conflicts and invalid inputs, no-sink matched sweeps, warnings and hard limits, overwrite refusal, both force kernels against direct integration, uniform-density zero force, signed asymmetry, exact cutoff edges, shell sums, endian/variable ordering, CLI output and agreement with the existing point-force script. A separate comparison against the generator at HEAD confirmed byte-for-byte identical default `CS0=1` `pluto.ini` output.
- PLUTO smoke check: generated `A_SOFT=1 MACH=0.5 LOG_LAMBDA_MAX=0.1 CELLS_PER_RBHL=2 SINK_RADIUS=0`, compiled with `make -j2 ARCH=Linux.gcc.defs`, and ran `./pluto -maxsteps 3` successfully on a 17x6x6 (612-cell) serial grid. Artifacts are under `/tmp/pluto_softening_smoke.1comWY/mach0.500_mp1.000_ll0.100_rbhl2.0_3d_asoft1`. The coarse/small box emits expected heuristic warnings and is only a smoke case. Initial output gave exactly zero radial forces. For positive-time input verification, the temporary case's output interval was shortened to `1.e-4` and the three-step smoke run repeated; the new tool read dump 1 and produced finite, nonzero perturbation forces. The sink log recorded radius zero and zero sink cells throughout.
- Test-development issues resolved: an initial Julia test import of DelimitedFiles attempted to write a read-only compilation cache; the final tests use Base table parsing and no external packages. An integration fixture initially omitted perturber coordinates needed by the existing one-case script; the fixture was corrected before the successful final test run.
- Documentation: updated README usage/parameters, current status, decisions, and next actions. Distinguished `r_B`, `r_BHL`, `r_soft`, analysis `r_cut`, and `r_sink`; added no literature calibration.
- Not verified: no production sweep, MPI execution, long-time stability, physical convergence, or completed Ostriker comparison. Larger softening can approach the box size; warnings are heuristics only. Existing single-case and Mach-sweep GAMMA defaults differ, and old non-unit-CS0 3D runs (plus the unchanged 2D generator) use the simplified BHL formula. Existing force analysis uses a point kernel outside its cutoff, unlike the softened dynamics; use the new diagnostic to compare definitions explicitly.
- Next steps: review the uncommitted implementation, then prepare a matched exploratory pair such as `A_SOFT_VALUES="2 1" MACH=0.5 GAMMA=1.6666 LOG_LAMBDA_MAX=1.5 CELLS_PER_RBHL=4 N_OUTPUT=10`; inspect grid and boundary ratios before scheduling runs. Compare density, pressure, local Mach, timesteps, and both radial force profiles at matching times. Vary box size, resolution, softening and analysis cutoff before interpreting convergence. No expensive sweep was launched.

## 2026-10-01 - Softening Benchmark Documentation Handoff

- Purpose: consolidate this session's implementation and local verification, explicitly preserving remote testing as unfinished work.
- Current implementation: committed as `5e1472a` (`test softening length param.`) on `dev/no-sink-variable-softening`; the worktree was clean before this documentation update. The earlier implementation entry describes its state before that commit.
- Changes made: added `docs/no_sink_softening_benchmark.md` with the implemented files, parameters/formulas, compatibility behavior, retained physical constraints, local test results, and a pending remote serial/MPI/Slurm verification procedure. Updated current status and next actions to distinguish this benchmark from older remote checks. Removed `docs/additional_task.md` after consolidating its requirements into the handoff, decisions and README; its original text remains in commit `5e1472a`.
- Verification: reviewed the documentation against the original request and recorded implementation results; checked local Markdown file links and ran `git diff --check`. Documentation only: no regression tests, PLUTO simulations, remote connections or job submissions were rerun in this step.
- Not verified: remote build/run and MPI/Slurm behavior for this benchmark remain untested; long-time stability, wake/force convergence and analytical agreement remain unestablished.
- Next steps: follow the remote verification procedure in the new benchmark document, then record commands, environment, job IDs and outcomes here. Production comparison follows remote smoke checks. The documentation changes are uncommitted.

## 2026-10-05 18:27 JST - CFL Comparison Note

- Purpose: preserve the user's CFL-only comparison without overstating completion or identifying an exclusive failure cause.
- Reported result: changing only CFL, the `0.2` run was running while the `0.4` run stopped. The reached time and normal completion of `0.2` are unconfirmed; other factors have not been tested in this comparison.
- Evidence: inspected `runs_detail/run_summary.txt`, the preparation script, and `exportlog` for the original failing case. It used `Mach=0.1`, `GAMMA=1.6666`, `r_soft=0.2475247525*r_B` (legacy `0.25*r_BHL`), no sink, and about two cells per softening radius. The log ends at step 244, `t=5.5816`, with Mach infinity and a `dt is too small (7.267096e-27)` abort. Separate logs for the new comparison runs were not inspected.
- Changes made: added the comparison and its limits to the benchmark handoff; updated current status and next actions to replace the outdated blanket statement that remote execution had not been performed. Recorded CFL sensitivity as a leading candidate, not proof that energy cancellation or other numerical factors are excluded.
- Verification: checked the documentation against the user's report and local artifacts; reviewed the diff and ran `git diff --check`. No simulations, regression tests, remote commands, or job submissions were run for this documentation-only update.
- Incomplete or untouched: existing uncommitted documentation changes and the prior deletion of `additional_task.md` were preserved. No source, generator, or CFL default was changed. The `0.2` run's completion, systematic MPI verification, other numerical factors, and wake/force convergence remain unverified.
- Next steps: retain both comparison runs' configuration/logs and record reached time and exit status, then test other factors separately at fixed CFL. Review the generator's `CFL=0.4` default before further 3D RK2 runs.

## 2026-10-20 19:10 JST - Planned Feature Changes

- Purpose: record requested additions/removal as future work, without implementing them.
- Changes made: documented raw `alpha=rho/rho0-1` plots with an axial profile preferred and 2D slices still optional; transverse velocity-gradient inflow with unresolved profile/initial-state choices; and removal of sink relaxation, parameters, logs, and dependencies while retaining the gravitational perturber and softening. Added scope and verification criteria to next actions, updated current status, and superseded the previous sink-retention/tuning policy in decisions and next actions.
- Verification: reviewed the plan against the request and existing plotting/sink code; checked Markdown links, whitespace, and the staged documentation-only diff. No implementation tests or simulations were run.
- Incomplete or untouched: all three features remain unimplemented. CFL defaults and numerical/physical validation status are unchanged. The pre-existing `docs/report.md` and its 2026-10-19 history entry are excluded from this commit and preserved as uncommitted work.
- Next steps: settle axis sampling, velocity profile/initial conditions, and old sink-configuration compatibility before separately authorizing implementation.

## 2026-10-20 19:27 JST - Configuration-File Setup Plan

- Purpose: plan reusable simulation setup files to avoid modifying tracked shell scripts or repeating long parameter commands.
- Changes made: added file-based setup as the fourth requested feature in next actions, current status, and decisions. Recorded TOML as the preferred candidate, continued generation of `pluto.ini`, tracked examples versus ignored trial files, per-run original/effective configuration records, candidate override precedence, legacy environment compatibility, validation, sweep handling, and future verification.
- Verification: checked documentation links/anchors, whitespace, and the staged documentation-only diff. No implementation tests or simulations were run.
- Incomplete or untouched: configuration loading, examples, ignore rules, and CLI behavior are not implemented; schema/parser and compatibility details remain open. Existing source code and CFL defaults are unchanged. The prior `docs/report.md` and its history entry remain uncommitted and excluded from this commit.
- Next steps: choose the schema, scope, parser dependencies, and override/migration rules before separately authorizing implementation.

## 2026-10-21 - Axial Alpha Profile Implementation And Verification

- Purpose: implement the confirmed first alpha plot and finish the verification interrupted in the previous session.
- Branch and scope: `dev/alpha-plot`, created from `9ef3e33`. Added `plot_alpha_profile_3d.jl` and `tests/test_alpha_profile_3d.jl`; updated README, current status, decisions, and next actions. Uses the existing radial diagnostic's metadata/grid readers without changing that script. No simulation physics, sink, CFL default, velocity-gradient, or TOML implementation was changed.
- Behavior: select the nearest positive-time snapshot in requested `ln(t*cs0/r_BHL)`; plot raw signed `rho/rho0-1` against `x-x_p` at `(y,z)=(y_p,z_p)`. Interpolate transversely from up to four x rows, use exact cell centers directly, and reject extrapolation. Read only the required rho rows from little/big endian single-file double output. Save PNG plus `.dat` with requested/actual times, rho0, sampled coordinates/weights, and x/rho/alpha values. Increased plot margins to accommodate axis labels including scientific-notation ticks.
- Numerical verification: `julia --startup-file=no tests/test_alpha_profile_3d.jl` passed 51 assertions. Tests cover log-time selection, nonzero/off-grid origins, uniform and signed density fields, exact centers, byte order and variable offsets, actual partial-read ranges, tables, and invalid inputs. A pre-existing real initial dump gave seven exactly-zero alpha samples and was correctly rejected for positive-time log-Lambda selection.
- Real-output smoke run: generated `A_SOFT=1 MACH=0.5 LOG_LAMBDA_MAX=0.1 CELLS_PER_RBHL=2 SINK_RADIUS=0` under `/tmp/pluto-alpha-smoke-u5xgnxqf/mach0.500_mp1.000_ll0.100_rbhl2.0_3d_asoft1`. The grid is 17x6x6 (612 cells). Only the temporary case's `pluto.ini` was adjusted to `CFL=0.2` and double-output interval `1.e-4`. Built with `make -j2 ARCH=Linux.gcc.defs PLUTO_DIR=/home/nkoba/PLUTO` and ran `./pluto -maxsteps 10` to normal termination. The deliberately small box emits boundary-distance heuristic warnings; this is an I/O smoke run, not a production benchmark.
- Real-data comparison: request `log Lambda=-7` selected snapshot 6, `t=0.000771561`, actual log Lambda `-6.943951271219381`. All 17 extracted densities exactly matched an independent direct four-cell average after reading the complete density volume. Alpha ranged from `-1.5916691187278786e-8` to `7.591485284841326e-7`. The numerical-check table and rendering-path table were identical.
- Rendering environment: the default Julia precompilation attempt failed because the user cache was read-only. Rendering was verified with `GKSwstype=100 julia --startup-file=no --compiled-modules=no`. Synthetic artifacts are `/tmp/pluto-alpha-render-vtwdf7ch/alpha.png` and `.dat`; real-data artifacts are `/tmp/pluto-alpha-smoke-u5xgnxqf/alpha_real.png` and `.dat`. Visually inspected both final PNGs: complete axis labels, requested/actual log Lambda, signed values, and zero/perturber reference lines are visible. The first margin adjustment was insufficient with scientific-notation ticks; the final 20 mm left margin resolved that clipping. Temporary artifacts may not persist.
- Documentation: removed the outdated “planning only” feature heading, updated its incoming anchors, and recorded implementation/verification separately from the remaining feature plans. Checked links and whitespace.
- Not verified: production-size/end-to-end remote plotting, evolved production-wake interpretation, force/physical convergence, multiple-file snapshots, and additional plotting axes/modes. Other requested features remain planned. Changes are uncommitted; no push or merge was performed.
- Next steps: review and commit this branch, then apply the documented command to a positive-time production snapshot. Keep that physical inspection separate from the completed numeric and small-run rendering checks.

## 2026-11-05 - No-Sink And CFL Test Results Clarification

- User-reported results: no-sink calculations do not break down; varying CFL below `1/dim` gave nearly unchanged results in the tested conditions. Individual run settings, paths, reached times and quantitative tolerances were not provided or independently checked here.
- Correction: softening sensitivity remains unverified; the recollection of weak dependence concerned CFL, not softening.
- Decision: study a non-accreting perturber; remove the sink first, implement TOML setup next, and introduce velocity gradients afterwards. Retain gravity, softening controls and diagnostics.
- Verification: reviewed these documentation changes against the user's clarification and checked whitespace. No simulations were rerun for this report.

## 2026-11-05 14:37 JST - Sink Removal Handoff

- Purpose: remove the unused absorbing sink for the non-accreting perturber model before implementing TOML setup. User-reported no-sink/CFL results were recorded first in `120e0ba` on main; implementation is on `dev/remove-sink`.
- Changes: removed sink relaxation/statistics/logging from `init_3d.c`, disabled INTERNAL_BOUNDARY, reduced user parameters from 16 to 13 and renumbered diagnostic parameters. Removed sink settings/suffixes from case and sweep generation. All three 3D generators reject the five formerly supported sink environment variables before creating cases/manifests, even empty or zero values. Updated generator tests and current usage/status documentation; retained historical records.
- Compatibility: old case files/output were not modified. Existing Julia readers accept old summary fields. Preserve old source, definitions and parameter files together for historical reruns; generate fresh directories for new cases. Do not silently reinterpret old sink-enabled runs. Gravity, softening controls/sweeps, force kernels and diagnostic behavior are preserved.
- Verification: shell syntax checks and `git diff --check` passed; Python generator tests passed 10 tests (including rejection across all 3 generators, 5 options and empty/zero/nonzero values); radial Julia tests passed 69 assertions; alpha-profile Julia tests passed 51 assertions.
- Serial comparison: generated old sink-disabled and new cases at `A_SOFT=1 MACH=0.5 LOG_LAMBDA_MAX=0.1 CELLS_PER_RBHL=2`. Both 17x6x6 grids compiled with `make -j2 ARCH=Linux.gcc.defs PLUTO_DIR=/home/nkoba/PLUTO` and completed `./pluto -maxsteps 10`. Only temporary case inputs used CFL=0.2 and output interval 1.e-4. New pluto.ini matches old input with the three sink entries removed. All 11 full-variable snapshots and dbl.out were byte-identical. Alpha profiles and radial force tables matched exactly between the old/new metadata formats. All 13 parameter indices match generated labels. A separate one-step low-threshold check emitted both sound-speed and Mach runtime alerts, with no sink logs.
- Artifacts: `/tmp/pluto-remove-sink-3p7cfgvk` contains baseline/removed cases, build/run logs, radial tables and a separate diagnostic case; temporary files may not persist. These are I/O and behavior-preservation checks, not physical-convergence evidence.
- Not verified: remote/MPI execution, production-size evolution, physical convergence and softening sensitivity. No PNG rerendering was needed because plotting code was untouched. Generator CFL=0.4 remains unchanged.
- Next: review the sink-removal branch, merge only when instructed, then design and implement TOML setup before velocity gradients. TOML and velocity-gradient code are untouched. No push or merge was performed in this implementation step.

## 2026-11-05 - TOML Specification

- Recorded the confirmed schema, sweep rules, defaults, diagnostic settings, path resolution, compatibility, and verification scope in `toml_setup.md` before implementation. No code changes or tests in this step; checked whitespace. Implementation will branch from the current sink-removal/CFL work without merging it into main.

## 2026-11-05 15:20 JST - TOML Setup Implementation Handoff

- Purpose: implement the confirmed TOML generation interface before velocity gradients. Specification committed as `ca4f400` on the sink-removal branch, then `dev/toml-setup` created; implementation committed as `e0f1a14`. No merge or push performed.
- Changes: Python 3.11+ tomllib loader plus shell entry point; typed schema/default validation; 3D single cases and one-parameter Mach/A_SOFT lists; staged generation with overwrite/name-collision protection; manifests; exact source copy and effective TOML with defaults, derived metadata, revision and dirty flag. Added three examples and ignored configs/local/. Reused existing generator, added CFL environment input/summary, retained user's 0.333 default and made Mach alerts disabled by default. Sound-speed and Mach thresholds/intervals are configurable. Existing execution scripts are unchanged.
- Verification: `python3 tests/test_toml_setup.py -v` passed 6 integration tests covering legacy-equivalent numeric settings, hostile inherited environment, paths with spaces, both sweeps, diagnostic settings, preservation records, invalid/unknown/conflicting values, later-case generation failure, name collisions and overwrite refusal. `python3 tests/test_softening_generation.py -v` passed 10 tests; Julia radial/alpha suites passed 69/51 assertions. Shell syntax and whitespace checks passed. Initial byte-for-byte legacy comparison failed only on equivalent float formatting (1e-06 versus 1.0e-6); the test now compares numeric tokens semantically and passed.
- Serial smoke: `/tmp/pluto-toml-smoke-ptdwc8dd/smoke.toml` generated a 17x6x6 case at Mach=0.5, A_SOFT=1, logLambda_max=0.1, CFL=0.2 and 10000 requested output intervals. Compiled with `make -j2 ARCH=Linux.gcc.defs PLUTO_DIR=/home/nkoba/PLUTO`, ran `./pluto -maxsteps 10` successfully. Sound-speed alerts had 6 records at steps 0/2/4/6/8/10; Mach alerts had 4 records at 0/3/6/9, matching configuration. Temporary artifacts may not persist. This is an I/O/runtime check, not physical convergence.
- Compatibility/limits: separate environment-variable entry points remain available. TOML ignores inherited simulation settings, rejects old sink keys, and never submits jobs. Effective TOML is archival (remove derived/provenance tables to reuse). Publication is staged but a filesystem/concurrency failure during copy can leave a partial destination; successful sweep members stay in its manifest.
- Not verified: remote Python/runtime/MPI/Slurm, production-scale runs, physical convergence, softening dependence. No plotting changes or PNG rerendering. Multiple sweep axes, 2D and per-key CLI overrides are out of scope.
- Next: review this branch and merge when instructed; then specify the transverse velocity profile and initial state. Current status/next actions updated to reflect completed TOML support. No user changes were included.

## 2026-11-05 - Julia TOML Rewrite And Readable Verification

- Purpose: follow the user's repository language preference, replacing this task's Python implementation/tests with Julia, and make test contents/results reviewable after execution. AGENTS.md policy edits are explicitly deferred.
- Changes: added scripts/prepare_from_toml.jl using standard-library TOML, changed the existing shell entry to invoke Julia, removed scripts/prepare_from_toml.py and tests/test_toml_setup.py, and added tests/test_toml_setup.jl. The schema, examples, validation, environment isolation, staged generation, overwrite/collision protection, manifests and original/effective records are preserved. Existing historical tests/test_softening_generation.py remains unchanged.
- Reporting: each of 29 scenarios prints a Japanese description and PASS/FAIL. The suite saves docs/test_reports/toml_setup_julia.md, including command, runtime version/revision/dirty state, check descriptions and failure details, and exits nonzero on failure. --report PATH.md selects a different report. Initial test development exposed a local stderr variable shadowing Base.stderr in error capture; fixed before the successful run.
- Verification: all 29 TOML scenarios passed; existing radial tests passed 69 assertions and alpha-profile tests passed 51. Shell syntax and whitespace checks passed. No Python was executed for this rewrite. Detailed scope/results are saved in the two test_reports documents rather than relying on conversation output.
- Serial smoke: artifacts under /tmp/pluto-toml-julia-smoke-M2Xn8l; generated via the actual shell/Julia entry, compiled with make -j2 ARCH=Linux.gcc.defs PLUTO_DIR=/home/nkoba/PLUTO and ran ./pluto -maxsteps 10 on 612 cells at CFL=0.2. Sound-speed alerts occurred at 0/2/4/6/8/10 and Mach alerts at 0/3/6/9, matching TOML. All 11 full-variable snapshots and dbl.out were byte-identical to the previous Python-generated smoke artifacts; the old implementation was not executed. Temporary artifacts may not persist.
- Not verified: remote Julia environment, MPI/Slurm, production-size runs, physical convergence and softening sensitivity. The smoke case is intentionally small and emits geometry warning heuristics. PNGs were not rerendered because analysis/plotting code was untouched.
- Next: review the Julia rewrite on dev/toml-setup, merge only when instructed; add the agreed Julia/other-language and test-reporting policies to AGENTS.md as a separate later task, then continue velocity-profile design. No merge or push was performed; unrelated user changes were absent.

## 2026-11-05 - Direct Generation And Explicit Sweep Settings

- Purpose: remove the unnecessary Git requirement and temporary case staging, and prevent accidental use of common sweep defaults. Output-path semantics and single-case defaults remain unchanged.
- Changes: optional Git provenance records metadata_available=false, revision=unavailable and dirty=unknown on command absence/failure or a copied tree without .git; warning is emitted and generation continues. Cases now use the existing shell generator directly at the requested destination. An internal CASE_MUST_BE_NEW flag extends its exclusive mkdir guard to TOML legacy-softening cases too. Successful cases are appended to a manifest immediately; its location is printed before generation, and geometry/cell-limit failures preserve earlier members.
- Sweep validation: every common field in physics/grid/time/output/limits/diagnostics must appear explicitly, except the swept key. Softening requires exactly one interface or the a_soft sweep. Missing settings are listed together before any case/manifest is created. Complete sweep examples were updated.
- Verification: Julia TOML suite passed all 34 scenarios. New checks cover copied non-Git trees, absent/failing Git commands, generation with an unusable TMPDIR, omission of each common field, grouped missing-key messages, alternative softening selection, retained successful members/manifests after a later failure or rounded-name collision, and updated examples. Existing single-case CLI, settings preservation and numeric equivalence with legacy generation still passed. The readable report is docs/test_reports/toml_setup_julia.md. Shell syntax and whitespace checks passed.
- Not rerun: Python tests, PLUTO compilation/evolution, Julia force/profile suites, or remote/MPI execution. Simulation and analysis code are untouched; this step tests generation/validation behavior. Previous runtime and numerical reports remain historical evidence rather than checks rerun here.
- Limitations: direct generation can leave a partially written failing case directory; only completed cases enter the manifest. Existing destinations are protected, so inspect partial output before retrying. The remote user's exact original Git error has not been supplied, but absence and nonzero-exit cases are now handled.
- Next: review the corrective commit on dev/toml-setup, then retry generation on the remote machine. No main merge, push, AGENTS.md policy edits or changes to job submission were performed.

## 2026-11-06 - Dated ChatGPT Handoff Report

- Purpose: prepare a standalone Japanese Markdown report for ChatGPT covering work since the prior report around 2026-10-19.
- Historical evidence: the 2026-10-20 log refers to an uncommitted docs/report.md and a 2026-10-19 log entry, but the original report body is absent from the current tree and Git history. Its exact contents and actual transfer to ChatGPT cannot be confirmed.
- Changes: added docs/report-2026-11-06.md with research context, alpha profiles, sink removal, CFL/softening clarification, final Julia TOML semantics, local verification versus user-reported remote generation, workflow policies and remaining velocity-gradient/numerical questions. Baseline was main/origin/main at f6784dd with these implementations integrated. Use dated, committed reports for future handoffs rather than overwriting prior reports.
- Verification: checked report statements against repository history, current TOML specifications, saved test reports and the user's remote-success report. Checked relative links, referenced commits and whitespace. Documentation only: no tests, simulations or remote commands were rerun; report distinguishes historical and user-reported evidence.
- Next: share the dated report with ChatGPT, then resume velocity-profile design and the outstanding numerical validation. No implementation changes, merge or push in this documentation step.

## 2026-11-12 - Conversation Documentation Reconciliation

- Purpose: compare the conversation with docs and capture missing operational detail without duplicating the implemented-feature report or inventing new results.
- Findings: implementation/verification, remote generation success, local AGENTS.md creation and dated-report conventions are already covered by report-2026-11-06.md. Some live documents still described AGENTS.md as future work. The sbatch generation-only command, reason for retaining disabled Mach alerts, and full pre-implementation briefing checklist needed a clearer durable entry.
- Changes: added docs/workflow_notes.md with these operational details and their evidence limits; linked it from current status/TOML specification and corrected the outdated AGENTS.md status in decisions/specification. Preserved the dated report and historical work-history entries. No changes to runtime behavior, instructions or ignore rules.
- Verification: compared wording with conversation, local AGENTS.md, tracked docs and Git state; checked new/changed relative links, Markdown fences, patch scope and whitespace. No tests, simulations, compilation, remote commands or job submissions were run for this documentation-only step. The sbatch example remains an unexecuted example, not evidence of a successful remote submission.
- Initial state: clean main at c3a3c27, one commit ahead of the locally stored origin/main reference f6784dd. No network refresh was performed. The remote-success report is historical user-provided evidence, not a new observation on 2026-11-12.
- Next: use the workflow notes and dated report as the resume points; velocity-profile design and numerical validation remain open. No push or merge in this step.

## 2026-11-16 18:56 JST - Normalized DF Resolution Table

- Purpose: compare resolution and A_soft at a common Mach and log Lambda, using the existing force definition and a plain-text table that can be replotted later.
- Branch: `dev/df-resolution-table`, created from clean local main at `0888070`. Branch creation required sandbox escalation because `.git` was read-only in the default sandbox; no unrelated changes were present.
- Changes: added `collect_df_resolution_3d.jl`, reading direct child cases and writing actual R_BHL/dx versus normalized DF columns sorted by A_soft. Uses rho-rho0, the existing point kernel, inclusive R_BHL cutoff and Fdf=Fx. Added an entry-point guard to `force_from_run.jl` so its readers/integral can be reused without invoking the CLI; the force calculation is unchanged. The collector requires consistent Mach and row resolution, rejects duplicates/malformed selected data, omits unreached results, preserves NaN gaps and records per-case time/provenance comments. `--force`/`-f` explicitly permits table replacement; analysis errors leave existing output intact. Final I/O errors may leave a partial/truncated table; no temporary-file staging is used.
- Dependencies/workflow: Julia standard libraries only for the collector; no drawing library, gnuplot, Python or Git runtime requirement. Per-resolution TOMLs retain the existing A_soft sweep and share output.runs_dir. No changes to generation, execution, submission or simulation physics. New verification is under `scripts/verify_df_resolution.jl` because new tests/ files are ignored; no ignore rule was changed.
- Verification: `julia --startup-file=no scripts/verify_df_resolution.jl` exited zero under Julia 1.12.6; all 18 described scenarios passed, including the analytic excess-cell force, cutoff/center behavior, old one-case CLI agreement, signs/normalization, row/column sorting, actual resolution, unreached/absent combinations, time-rounding tolerance, endian/field ordering, rejection paths, real CLI exit status and both overwrite flags. Existing radial-force 69 and alpha-profile 51 assertions passed as subprocess suites. Full readable results are in `docs/test_reports/df_resolution.md`. Reviewed intended changes and ran `git diff --check` successfully.
- Documentation: added `docs/df_resolution_table.md` and updated README, current status, next actions and decisions. Output is `.dat` only; PNG generation was explicitly deferred by the user.
- Not verified: no PLUTO compilation/evolution, production case analysis, remote command, MPI/Slurm execution, plot rendering or physical-convergence check. Other Julia versions were not tested.
- Next: run `julia collect_df_resolution_3d.jl RUNS_DIR LOG_LAMBDA` on the completed production cases; inspect the normalized DF table and actual-time comments, then replot as desired. No merge or push is part of this task.

## 2026-11-20 14:52 JST - ChatGPT Update Report

- Purpose: prepare a standalone Japanese report of updates since the 2026-11-06 ChatGPT handoff, following the existing dated-report convention. Initial state was clean main at `2118656`; the locally stored origin/main reference matched, without a network refresh.
- Changes: added `docs/report-2026-11-20.md`, covering the 2026-11-12 operational documentation and 2026-11-16 normalized DF resolution collector. Includes research context, commands and path rules, actual-resolution/time selection, force conventions, missing-data/overwrite behavior, dependencies, historical verification and remaining numerical/velocity-gradient work. Preserved the previous report and runtime code.
- Verification: compared claims with `git log c3a3c27..HEAD`, relevant diffs, current collector code, specifications, workflow notes and the saved DF verification report. Reviewed the full new-file diff with `git diff --no-index -- /dev/null docs/report-2026-11-20.md` (exit 1 denotes the expected new-file difference). Julia standard-library inline checks confirmed all 8 report links resolve, all 3 referenced commits exist, code fences balance and no trailing whitespace is present. `git diff --check` passed. The 18 scenarios and 69/51 assertions in the report are historical results from 2026-11-16, not newly executed tests.
- Not verified: no numerical test rerun, PLUTO build/evolution, production analysis, rendering, remote command, MPI/Slurm run or physical-convergence check. This session adds documentation only; no runtime dependency or workflow change.
- Next: share `docs/report-2026-11-20.md` with ChatGPT; resume production resolution/softening comparisons or velocity-profile design. Commit this report and log locally; no push or merge is included.

## 2026-12-15 — Signed radial DF

- Shared the radial cell loop and snapshot selection while preserving the
  legacy CLI and standard DF. Added logarithmic tables with separate tails
  and comparison plots for multiple runs.
- [Usage and conventions](df_radial_profile.md) and
  [verification](test_reports/df_radial_profile.md) cover synthetic force
  checks, existing regressions and rendering. No production cases were run.
