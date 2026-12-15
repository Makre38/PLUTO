using Test, Dates
module Fixtures
include("verify_df_resolution.jl")
end
include("../df_radial_profile_3d.jl")
const R = DFRadial3D
const verify = Fixtures.verify

function synthetic(x, rho; rbhl=1.0)
    d = ones(length(x))
    c = (; mp=2.0, rho0=3.0, norm=4π*3*2^2/4^2, origin=(0.,0.,0.),
         summary=Dict("rsoft"=>"0.25"), rbhl, resolution=rbhl)
    s = (; rho, x, y=x, z=x, dx=d, dy=d, dz=d)
    return c,s
end

function numerical()
    x = collect(-4.0:4.0)
    q = R.edges(1.,4.,2)
    verify("Uniform and spherical density cancel in each shell and the tail") do
        for rho in (fill(3.,9,9,9), [3+exp(-(a^2+b^2+c^2)/4) for a=x,b=x,c=x])
            p = R.profile(synthetic(x,rho)..., q)
            @test all(row -> maximum(abs, row[9:12]) < 1e-13, p.rows)
            @test abs(p.tail) < 1e-13
        end
    end
    verify("Signed contributions on the inner, shared and outer edges, excluding the center") do
        rho = fill(3.,9,9,9)
        rho[[5,4,7,9],5,5] .= [999.,4.,5.,7.]
        c,s = synthetic(x,rho)
        p = R.profile(c,s,q)
        @test first(p.rows)[9] == -2
        @test last(p.rows)[9] == 1
        @test p.tail == 0.5
        @test first(p.rows)[10] ≈ -2/c.norm
        @test first(p.rows)[11] ≈ -2/(c.norm*log(2))
        @test last(p.rows)[12] ≈ -1/c.norm
        @test sum(r[8] for r in p.rows)+p.tail_count == length(rho)-1
        @test all(r -> r[13]==1, p.rows)
        @test R.profile(c,s,[0.01,0.02]).rows[1][8:12] == (0,0.,0.,0.,0.)
    end
    verify("Independent direct sums, scaled edges, cell counts and standard DF including tail") do
        rho = [3 + sin(a+2b+3c) for a=x,b=x,c=x]
        c,s = synthetic(x,rho; rbhl=1.25)
        p = R.profile(c,s,R.edges(1.,3.9,11))
        total = 0.
        for row in p.rows
            direct = 0.
            count = 0
            for i in CartesianIndices(rho)
                a,b,d = map(k->x[k],Tuple(i))
                r = sqrt(a*a+b*b+d*d)
                row[1] <= r < row[2] || continue
                direct += 2*(rho[i]-3)*a/r^3
                count += 1
            end
            total += direct
            @test row[8] == count
            @test row[9] ≈ direct atol=1e-13
            @test row[12] ≈ total/c.norm atol=1e-13
            @test row[6] ≈ sqrt(row[4]*row[5])
            @test row[3] ≈ row[6]*c.rbhl
            @test row[7] ≈ log(3.9)/11
        end
        fx = R.DF.OneCase.compute_force_3d(rho,x,x,x,s.dx,s.dy,s.dz;
            mp=c.mp,rho0=c.rho0,xp=0.,yp=0.,zp=0.,rcut=c.rbhl)[1]
        @test total + p.tail ≈ fx atol=1e-13
        @test last(p.rows)[13] == 0
    end
    verify("Binary inputs, time selection, geometry, CLI and output protection") do
        mktempdir() do root
            f = Fixtures.fixture(root,"case"; endian="big")
            file = joinpath(root,"result.dat")
            args = [f.path,"--r-max","4","--bins","2","--output",file]
            script = joinpath(dirname(@__DIR__),"df_radial_profile_3d.jl")
            result = Fixtures.cli([args;"0.2"];script)
            result.ok || error(result.stderr)
            table = Fixtures.rows(file)
            @test length(table)==2 && length(first(table))==14
            @test table[1][9] ≈ f.expected_raw(2)
            @test table[1][13] == 0
            data = read(file,String)
            @test occursin("# r_full = 0.5\n",data)
            @test occursin("# actual_log_lambda = 0.0\n",data)
            @test occursin("# log_lambda_offset = -0.2\n",data)
            @test_throws Exception R.main([args;"0"])
            @test read(file,String)==data
            args[end] = joinpath(root,"another.dat")
            for options in (["2"],["--snapshot","0"],["0","--snapshot","1"],
                            ["--r-min","0","0"],["--r-min","4","0"])
                @test_throws Exception R.main([args;options])
                @test !ispath(args[end])
            end
            g = Fixtures.fixture(root,"little")
            args[1] = g.path
            R.main([args;"--snapshot";"2"])
            @test Fixtures.rows(args[end]) == table
        end
    end
end

function main(args)
    length(args)==2 && args[1]=="--report" || error("Use --report NEW_FILE.md")
    path = abspath(args[2])
    endswith(path,".md") && !ispath(path) || error("Expected a new .md path")
    numerical()
    results = Fixtures.RESULTS
    passed = count(r->r.passed, results)
    mktempdir(dirname(path)) do dir
        tmp = joinpath(dir,"report.md")
        open(tmp,"w") do io
            println(io,"# Radial DF verification\n")
            println(io,"- $(now()), Julia $VERSION")
            println(io,"- Command: `julia --startup-file=no scripts/verify_df_radial_profile.jl --report $(args[2])`")
            println(io,"- Synthetic inputs only. No PLUTO evolution, production data or convergence study.")
            println(io,"- $passed / $(length(results)) scenarios passed.\n")
            for r in results
                println(io, "- ", r.passed ? "PASS" : "FAIL", " — ", r.description)
                r.passed || println(io, "\n```\n", r.detail, "\n```\n")
            end
        end
        hardlink(tmp,path)
    end
    return passed==length(results) ? 0 : 1
end

exit(main(ARGS))
