using Test
module Fixtures
include("verify_df_resolution.jl")
end
include("../plot_3d_diagnostics.jl")

@testset "Diagnostic color limits" begin
    @testset "CLI and automatic scaling" begin
        @test parse_cli_args(["run"]).clims === nothing
        @test parse_cli_args(["run","--clims","-0.5, 1e-1"]).clims == (-0.5,0.1)
        @test parse_cli_args(["--clims=-1,2","run"]).clims == (-1.,2.)
        for value in ("", "1", ",2", "1,", "1,2,3", "bad,1", "NaN,1", "0,Inf",
                      "-Inf,1", "0,1e999", "2,2", "3,2")
            @test_throws ErrorException parse_cli_args(["run","--clims",value])
        end
        @test_throws ErrorException parse_cli_args(["run","--clims"])
        @test_throws ErrorException parse_cli_args(["run","--clims=0,1","--clims","1,2"])
        @test_throws ErrorException parse_cli_args(["run","--quantity","dfx","--animate"])
        for q in VALID_QUANTITIES
            opts = parse_cli_args(["run","--quantity",q])
            expected = q in ("speed","mach") ? (1.,3.) : (-3.,3.)
            @test diagnostic_clims(opts, [[1.,NaN],[3.]]) == expected
        end
        @test finite_clims([[0.]];symmetric=true) == (-1.,1.)
        @test finite_clims([[NaN]];symmetric=false) == (-1.,1.)
    end

    @testset "Shared limits on transformed XY/XZ slices and selected frames" begin
        mktempdir() do dir
            f = Fixtures.fixture(dir,"case"; logs=[0.,1.])
            Fixtures.replace_text(joinpath(f.out,"dbl.out"), "0 0.000000e+00 ", "0 2.500000e-01 ")
            # Source at (0.5,0.5,0.5). Separate extrema on each plane.
            for index in 0:2
                rho = fill(3.,4,2,2)
                rho[1,1,2] = 1.5
                rho[4,2,1] = 3. * 10.0^(index+1)
                rho[2,1,1] = 3e8 # outside both planes
                write(joinpath(f.out,@sprintf("data.%04d.dbl",index)),
                      htol.(reinterpret(UInt64,[zeros(16);vec(rho);zeros(16)])))
            end
            function render(name, args, expected)
                path = joinpath(dir,name)
                log = joinpath(dir,name*".log")
                open(log,"w") do io
                    redirect_stdout(io) do
                        main([f.path;args;"--output";path])
                    end
                end
                @test filter(l->startswith(l,"Color limits"),readlines(log)) == [expected]
                @test filesize(path)>100
                return path
            end
            auto = "Color limits (auto): -2.0, 2.0"
            fixed = "Color limits (manual): -0.25, 0.75"
            anim = ["--animate","--max-frames","2"]
            png = render("auto.png",["0"],auto)
            manual = render("fixed.png",["0","--clims","-0.25,0.75"],fixed)
            @test read(png) != read(manual)
            for (stem,opts,limits,still) in (("auto",anim,auto,png),
                    ("fixed",[anim;"--clims=-0.25,0.75"],fixed,manual))
                html = render(stem*".html",opts,limits)
                @test occursin("frame_0002.png",read(html,String))
                frames = joinpath(dir,stem*"_frames")
                @test length(readdir(frames)) == 2
                @test read(joinpath(frames,"frame_0002.png")) == read(still)
                # Frame one alone would auto-scale to (-1,1). Check that it
                # instead uses the same global limits as the second frame.
                range_arg = stem == "auto" ? "-2,2" : "-0.25,0.75"
                first_png = render(stem*"_first.png", ["-0.7","--clims",range_arg],
                                   replace(limits, "(auto)"=>"(manual)"))
                @test read(joinpath(frames,"frame_0001.png")) == read(first_png)
                gifpath = render(stem*".gif",opts,limits)
                @test startswith(String(read(gifpath)[1:6]),"GIF")
            end
        end
    end
end
