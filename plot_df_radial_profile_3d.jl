module PlotDFRadial3D

using Printf
const USAGE = "julia plot_df_radial_profile_3d.jl A.dat [B.dat ...] --output-prefix PATH"

function read_profile(path)
    header = Dict{String,String}()
    rows = Vector{Float64}[]
    for line in eachline(path)
        isempty(strip(line)) && continue
        if startswith(line, "#")
            if occursin(" = ", line)
                key,value = split(line[2:end]," = ";limit=2)
                header[strip(key)] = strip(value)
            end
            continue
        end
        row = parse.(Float64,split(line))
        length(row)==14 && all(isfinite,row) || error("Invalid row in $path")
        0 < row[4] < row[6] < row[5] && row[8]>=0 && row[13] in (0,1) ||
            error("Invalid shell in $path")
        isempty(rows) || rows[end][5] == row[4] || error("Noncontiguous bins in $path")
        push!(rows,row)
    end
    header["format"]=="df_radial_v1" && header["kernel"]=="point" &&
        header["interval"]=="[inner,outer)" || error("Unsupported DF convention in $path")
    !isempty(rows) && length(rows)==parse(Int,header["bins"]) || error("Missing bins in $path")
    column(i) = [r[i] for r in rows]
    number(k) = parse(Float64,header[k])
    edges = [rows[1][4];column(5)]
    return (; path, edges, mid=column(6), differential=column(11), cumulative=column(12),
            counts=column(8), full=column(13), mach=number("mach"), a=number("a_soft"),
            resolution=number("cells_per_rbhl_x"), actual=number("actual_log_lambda"),
            time=number("time"), snapshot=header["snapshot"])
end

function compare(paths)
    profiles = read_profile.(paths)
    ref = first(profiles)
    for p in profiles
        p.edges == ref.edges || error("Dimensionless edges differ in $(p.path)")
        p.mach == ref.mach || @warn "Mach differs" p.path p.mach ref.mach
        if p.actual != ref.actual
            @warn "Actual log Lambda differs" p.path p.actual ref.actual offset=p.actual-ref.actual
        end
        println("$(p.path) snapshot=$(p.snapshot) t=$(p.time) log Lambda=$(p.actual)")
    end
    return profiles
end

function series(p, cumulative)
    if cumulative
        return p.edges, [0.; p.cumulative]
    end
    return p.mid, ifelse.(p.counts .> 0, p.differential, NaN)
end

function draw(profiles,cumulative)
    ylabel = cumulative ? "Cumulative Fx / F0" : "d(Fx / F0) / d ln r"
    plt = Plots.plot(;xlabel="r / r_BHL", ylabel, xscale=:log10, yscale=:identity,
        size=(1100,650), legend=:outerright, gridalpha=0.25,
        title="Radial drag   |   dashed: shell extends outside box",
        left_margin=8*Plots.mm, bottom_margin=5*Plots.mm)
    Plots.hline!(plt,[0.];color=:gray, label="", linewidth=1)
    for (i,p) in enumerate(profiles)
        x,y = series(p,cumulative)
        label = @sprintf("%d   A=%.5g   R/dx=%.5g   ln L=%.6g",i,p.a,p.resolution,p.actual)
        lastfull = count(==(1),p.full) + Int(cumulative)
        # Share the last full point to show the transition without a gap.
        for (idx,style) in ((1:lastfull,:solid),(max(1,lastfull):length(x),:dash))
            isempty(idx) && continue
            style==:dash && lastfull==length(x) && continue
            Plots.plot!(plt,x[idx],y[idx]; label, color=i, linestyle=style,
                linewidth=2, marker=:circle, markersize=2, markerstrokewidth=0)
            label = ""
        end
    end
    return plt
end

function main(args=ARGS)
    args == ["--help"] && return println(USAGE)
    length(args)>=3 && args[end-1]=="--output-prefix" && !isempty(args[end]) || error(USAGE)
    prefix = abspath(args[end])
    paths = [prefix*"_dfdlnr.png", prefix*"_cumulative.png"]
    any(p->ispath(p)||islink(p),paths) && error("Output exists for $prefix")
    profiles = compare(args[1:end-2])
    @eval import Plots
    Base.invokelatest(render,profiles,paths)
end

function render(profiles,paths)
    mktempdir(dirname(first(paths))) do dir
        staged = joinpath.(dir,basename.(paths))
        for (path,cumulative) in zip(staged,(false,true))
            Plots.savefig(draw(profiles,cumulative),path)
        end
        for (src,dst) in zip(staged,paths)
            hardlink(src,dst)
            println("Wrote $dst")
        end
    end
end

end

if abspath(PROGRAM_FILE)==@__FILE__
    PlotDFRadial3D.main()
end
