# Signed radial DF in 3D

From the repository root, give each run a new table path. Use the same
dimensionless interval and bin count for every run in a comparison.

```bash
julia df_radial_profile_3d.jl RUN_A 2.0 --r-max 100 --bins 32 --output A.dat
julia df_radial_profile_3d.jl RUN_B 2.0 --r-max 100 --bins 32 --output B.dat
julia df_radial_profile_3d.jl RUN_A --snapshot 20 --r-min 0.1 --r-max 10 --output inner.dat
```

The numeric CLI uses Julia standard libraries. Paths are relative to the
working directory. The output parent must exist and support hard links.
Publication uses a temporary directory there and fails if the destination
already exists. Each invocation reads one density array. It does not prepare
or run simulations.

Inputs follow [the resolution collector](df_resolution_table.md), including
3D run_summary.txt, grid.out, dbl.out and single_file double snapshots.
The run must also record positive rsoft. Specify either a positive-time
snapshot index or a target ln(cs0 t / r_BHL). The collector's reach test
(tolerance 1e-6) and nearest log time selection apply to targets. Equal
distances select the first entry. No time interpolation is performed.

## Convention

Set q = r / r_BHL. The default lower edge is 1. Supply a larger upper
edge explicitly. The default is 64 logarithmic bins. Each finite shell
includes its lower edge and excludes its upper edge. The central cell at
r = 0 is excluded. For each cell center relative to the perturber, sum
Mp (rho - rho0) x dV / r^3 with G = 1. Keep the sign for flow along +x.
F0 = 4 pi rho0 Mp^2 / cs0^2. The standard DF uses the point kernel even
for Plummer runs. Changing the lower edge changes the observable.

The legacy force_radial_profile_3d.jl retains its 17 columns, (lo,hi]
shells, point and softened vectors, exterior cumulative sums, linear
bins and arbitrary physical cutoffs.

## df_radial_v1 table

One whitespace-separated row per finite shell. Headers beginning with
`#` record the run, selected file and snapshot, actual and requested times,
physical parameters, grid geometry and force totals.

| Columns | Meaning |
|---|---|
| 1–3 | Inner, outer and geometric mean radii in code units |
| 4–6 | Corresponding q values |
| 7–8 | Natural log width and cell count |
| 9–11 | Signed shell Fx, Fx/F0, then Fx/F0 divided by log width |
| 12 | Cumulative Fx/F0 from q_min up to but excluding q_outer |
| 13 | 1 if the entire shell fits inside the box, otherwise 0 |
| 14 | Radial width divided by actual x spacing |

The unbounded last interval q >= q_max includes only simulated cells.
Its count and forces appear as tail_ncell, tail_Fx and tail_Fx_norm.
It has no assigned midpoint or logarithmic derivative. The last cumulative
value plus tail_Fx_norm equals Fx_norm_above_min. At q_min = 1 compare
this total with standard DF for the same snapshot, allowing summation error.

r_full is the shortest distance from the source to a box face reconstructed
from grid centers and widths. Beyond q_full = r_full/r_BHL the measured
contribution samples only part of a sphere. There is no volume correction.
Inspect ncell and dr_over_dx before interpreting narrow bins. An empty bin
has zero sum but carries no density measurement.

## Comparison plots

```bash
julia plot_df_radial_profile_3d.jl A.dat B.dat --output-prefix comparison
```

Use an environment with the existing Plots.jl package. The command prints
the input paths in legend order with selected times and snapshot indices.
It warns about unequal Mach and actual log times. It rejects mismatched
dimensionless bin edges, formats and kernel or interval conventions.
Check the headers for other physical or resolution differences.

* `comparison_dfdlnr.png` shows signed normalized force per natural log
  radius at geometric centers. Empty bins break the line.
* `comparison_cumulative.png` starts at zero and plots the cumulative
  value at each outer edge. Empty bins leave the sum unchanged.

Both use a logarithmic radius axis and a linear force axis. Dashed
segments include shells extending beyond the nearest box face. The
legend lists input index, A_soft, actual r_BHL/dx and actual log Lambda.
The command renders both PNGs before publishing them separately without
overwrite. If the second destination appears during publication the first
completed file remains. Temporary files are cleaned up.

## Synthetic verification

Use new paths. The numerical tests run without Plots. The optional render
test saves two example tables and two PNGs in a new directory.

```bash
julia --startup-file=no scripts/verify_df_radial_profile.jl --report results.md
julia --startup-file=no scripts/verify_df_radial_plots.jl
julia --startup-file=no scripts/verify_df_radial_plots.jl --render example
```
