## Description #############################################################################
#
# Tests of the render context and of the capability detection.
#
############################################################################################

@testset "Render Context" verbose = true begin
    @testset "Explicit Values" begin
        ctx = PT.RenderContext(
            devnull;
            display_size = (10, 30),
            color = true,
            unicode = false,
            interactive = true,
        )

        @test ctx.display_size == (10, 30)
        @test ctx.color
        @test !ctx.unicode
        @test ctx.interactive

        @test !PT.RenderContext(devnull; color = false).color
        @test PT.RenderContext(devnull; color = true).color

        # The number of colors is not an option.
        @test_throws TypeError PT.RenderContext(devnull; color = :truecolor)
        @test_throws TypeError pretty_terminal(String, "x"; color = :truecolor)
    end

    @testset "Detection From the IO" begin
        io = IOContext(IOBuffer(), :displaysize => (7, 33), :color => true)
        ctx = PT.RenderContext(io)

        @test ctx.display_size == (7, 33)
        @test ctx.color
        @test !ctx.interactive

        @test !PT.RenderContext(IOBuffer()).color
        @test !PT.RenderContext(IOBuffer()).interactive
    end

    @testset "Detection From the Environment" begin
        withenv("LC_ALL" => nothing, "LC_CTYPE" => nothing, "LANG" => "en_US.UTF-8") do
            @test PT._context__detect_unicode()
        end

        withenv("LC_ALL" => "C", "LC_CTYPE" => nothing, "LANG" => "en_US.UTF-8") do
            @test !PT._context__detect_unicode()
        end

        withenv(
            "LC_ALL" => nothing, "LC_CTYPE" => nothing, "LANG" => nothing, "TERM" => "linux"
        ) do
            @test !PT._context__detect_unicode()
        end

        # `NO_COLOR` disables colors unless the IO asks for them explicitly.
        withenv("NO_COLOR" => "1") do
            @test !PT.RenderContext(IOBuffer()).color
            @test PT.RenderContext(IOContext(IOBuffer(), :color => true)).color
        end
    end
end
