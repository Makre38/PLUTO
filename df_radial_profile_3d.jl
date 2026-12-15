module DFRadial3D

include("force_radial_profile_3d.jl")
include("collect_df_resolution_3d.jl")
const RP = ForceRadialProfile3D
const DF = DFResolution3D
const USAGE = "julia df_radial_profile_3d.jl RUN_DIR (LOG_LAMBDA | --snapshot INDEX) --r-max Q --output FILE.dat [--r-min 1] [--bins 64]"
const COLUMNS = "r_inner r_outer r_mid q_inner q_outer q_mid dlnr ncell dFx dFx_norm dFx_norm_dlnr Fx_norm_cumulative full_shell dr_over_dx"

function parse_cli(args)
    isempty(args) && error(USAGE)
    run = abspath(first(args))
    opts = Dict{String,String}()
    target = nothing
    i = 2
    while i <= length(args)
        key = args[i]
        if key in ("--snapshot", "--bins", "--r-min", "--r-max", "--output")
            i < length(args) && !haskey(opts, key) || error("Missing or duplicate $key")
            opts[key] = args[i+1]
            i += 2
        else
            target === nothing && !startswith(key, "--") || error(USAGE)
            target = parse(Float64, key)
            isfinite(target) || error("Expected finite log Lambda")
            i += 1
        end
    end
    snapshot = haskey(opts, "--snapshot") ? parse(Int, opts["--snapshot"]) : nothing
    (snapshot === nothing) ⊻ (target === nothing) || error(USAGE)
    snapshot === nothing || snapshot >= 0 || error("Negative snapshot")
    haskey(opts, "--output") && haskey(opts, "--r-max") || error(USAGE)
    output = abspath(opts["--output"])
    DF.check_destination(output, false)
    lo = parse(Float64, get(opts, "--r-min", "1"))
    hi = parse(Float64, opts["--r-max"])
    n = parse(Int, get(opts, "--bins", "64"))
    return (; run, target, snapshot, output, q=edges(lo, hi, n))
end

function edges(lo, hi, n)
    0 < lo < hi && isfinite(hi) && n > 0 || error("Require 0 < r-min < r-max and positive bins")
    q = exp.(range(log(lo), log(hi); length=n+1))
    q[1], q[end] = lo, hi  # exp(log(q)) need not round back to q
    RP.validate_cuts(q)
end

function profile(case, s, q)
    centers = (s.x, s.y, s.z)
    widths = (s.dx, s.dy, s.dz)
    origin = case.origin
    bounds = map(centers, widths) do x, dx
        (first(x)-first(dx)/2, last(x)+last(dx)/2)
    end
    full = minimum(min(p-a, b-p) for (p,(a,b)) in zip(origin,bounds))
    full >= 0 || error("Perturber lies outside the grid")
    rsoft = DF.number(case.summary, "rsoft")
    cuts = q .* case.rbhl
    first(cuts) > 0 || error("Nonpositive physical cutoff")
    shell, counts = RP.integrate_shells(s.rho, centers, widths, cuts;
        mp=case.mp, rho0=case.rho0, rsoft, origin, standard=true)
    all(isfinite, shell) || error("Nonfinite shell force")
    cumulative = cumsum(shell[1:end-1,1]) ./ case.norm
    dx = case.rbhl / case.resolution
    rows = map(eachindex(cumulative)) do i
        a, b = cuts[i], cuts[i+1]
        u, v = q[i], q[i+1]
        dlnr = log1p((v-u)/u)
        fx = shell[i,1]
        df = fx / case.norm
        mid = sqrt(u)*sqrt(v)
        row = (a,b,mid*case.rbhl,u,v,mid,dlnr,counts[i],fx,df,df/dlnr,
               cumulative[i],Int(b <= full),(b-a)/dx)
        all(isfinite, row) || error("Invalid value in shell $i")
        row
    end
    return (; rows, bounds, full, tail=shell[end,1], tail_count=counts[end], rsoft)
end

function write_profile(io, c, s, p, target)
    actual = DF.log_time(s.meta, c)
    total = p.rows[end][12]
    tail = p.tail / c.norm
    metadata = (format="df_radial_v1", kernel="point", interval="[inner,outer)",
        run_dir=c.path, data=s.data, snapshot=s.meta.index, time=s.meta.time,
        target_log_lambda=target, actual_log_lambda=actual,
        log_lambda_offset=target === nothing ? nothing : actual-target,
        mach=c.mach, mp=c.mp, rho0=c.rho0, cs0=c.cs0, gamma=get(c.summary,"gamma","unknown"),
        origin=c.origin, rbondi=c.mp/c.cs0^2, rbhl=c.rbhl, rsoft=p.rsoft, a_soft=c.a_soft,
        dimensions=size(s.rho), bounds=p.bounds, dx_range=extrema(s.dx),
        dy_range=extrema(s.dy), dz_range=extrema(s.dz),
        cells_per_rbhl_target=c.target_resolution, cells_per_rbhl_x=c.resolution,
        r_full=p.full, q_full=p.full/c.rbhl, F0=c.norm, bins=length(p.rows),
        q_min=p.rows[1][4], q_max=p.rows[end][5], finite_Fx_norm=total,
        tail_ncell=p.tail_count, tail_Fx=p.tail, tail_Fx_norm=tail,
        Fx_norm_above_min=total+tail)
    for (key, value) in pairs(metadata)
        println(io, "# $key = $value")
    end
    println(io, "# ", COLUMNS)
    for row in p.rows
        println(io, join(row, ' '))
    end
end

function main(args=ARGS)
    args == ["--help"] && return println(USAGE)
    o = parse_cli(args)
    c = DF.read_case(o.run)
    s = DF.load_snapshot(c, o.target; snapshot=o.snapshot)
    s === nothing && error("No positive-time output reaching requested time in $(o.run)")
    p = profile(c, s, o.q)
    mktempdir(dirname(o.output)) do tmp
        staged = joinpath(tmp, "profile.dat")
        open(io -> write_profile(io,c,s,p,o.target), staged, "w")
        hardlink(staged, o.output) # atomically fail if the destination has appeared
    end
    println("Wrote $(o.output) (snapshot $(s.meta.index), log Lambda=$(DF.log_time(s.meta,c)))")
end

end

if abspath(PROGRAM_FILE) == @__FILE__
    DFRadial3D.main()
end
