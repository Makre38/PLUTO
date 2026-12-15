using Test
include("../df_radial_profile_3d.jl")
include("../plot_df_radial_profile_3d.jl")
const P = PlotDFRadial3D
const R = DFRadial3D

# Synthetic, signed perturbations on a centered Cartesian grid.
function example(root, a, time)
    x = collect(-12.:12.)
    d = ones(length(x))
    c = (; mp=1.,rho0=1.,norm=4π, origin=(0.,0.,0.),rbhl=1.,resolution=1.,
        target_resolution=1., summary=Dict("rsoft"=>string(2.69/a)), mach=1.3,
        cs0=1., a_soft=a, path=root)
    rho = [1+0.5*sign(i)*sin(hypot(i,j,k)/3+a) for i=x,j=x,k=x]
    s = (; x,y=x,z=x,dx=d,dy=d,dz=d,rho,meta=(;index=1,time),data="synthetic")
    p = R.profile(c,s,R.edges(1.,21.,20))
    path = joinpath(root,"A$a.dat")
    open(io->R.write_profile(io,c,s,p,0.),path,"w")
    path
end

function verify(root,render)
    files = [example(root,1.,1.),example(root,2.,1.01)]
    a,b = @test_logs (:warn,r"Actual log Lambda differs") P.compare(files)
    x,y = P.series(a,false)
    @test minimum(filter(isfinite,y)) < 0 < maximum(filter(isfinite,y))
    @test isnan.(y) == (a.counts .== 0)
    @test any(iszero,a.full) && any(isone,a.full)
    @test P.series(a,true) == (a.edges,[0.; a.cumulative])
    bad = joinpath(root,"bad.dat")
    data = read(files[1],String)
    for (from,to) in (("kernel = point","kernel = softened"),
                      ("[inner,outer)","(inner,outer]"))
        write(bad,replace(data,from=>to))
        @test_throws ErrorException P.read_profile(bad)
    end
    lines = split(data,'\n')
    i = findfirst(l->!startswith(l,"#"),lines)
    row = split(lines[i])
    row[4] = "0.99"
    lines[i] = join(row," ")
    write(bad,join(lines,'\n'))
    @test_throws ErrorException P.compare([files[1],bad])
    if render
        prefix = joinpath(root,"comparison")
        args = [files;"--output-prefix";prefix]
        P.main(args)
        for suffix in ("_dfdlnr.png","_cumulative.png")
            bytes = read(prefix*suffix)
            @test length(bytes)>1000 && bytes[1:8]==[137,80,78,71,13,10,26,10]
        end
        @test_throws ErrorException P.main(args)
    end
end

@testset "Radial comparison" begin
    if isempty(ARGS)
        mktempdir(root->verify(root,false))
    else
        length(ARGS)==2 && ARGS[1]=="--render" || error("Use --render NEW_DIRECTORY")
        verify(mkdir(ARGS[2]),true)
    end
end
