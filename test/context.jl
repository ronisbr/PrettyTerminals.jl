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
            color = :ansi256,
            unicode = false,
            interactive = true,
        )

        @test ctx.display_size == (10, 30)
        @test ctx.color === :ansi256
        @test !ctx.unicode
        @test ctx.interactive

        @test PT.RenderContext(devnull; color = false).color === :none
        @test PT.RenderContext(devnull; color = true).color !== :none
        @test_throws ArgumentError PT.RenderContext(devnull; color = :many)
    end

    @testset "Detection From the IO" begin
        io = IOContext(IOBuffer(), :displaysize => (7, 33), :color => true)
        ctx = PT.RenderContext(io)

        @test ctx.display_size == (7, 33)
        @test ctx.color !== :none
        @test !ctx.interactive

        @test PT.RenderContext(IOBuffer()).color === :none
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

        withenv("COLORTERM" => "truecolor") do
            @test PT._context__detect_color_depth() === :truecolor
        end

        withenv("COLORTERM" => nothing, "TERM" => "xterm-256color") do
            @test PT._context__detect_color_depth() === :ansi256
        end

        withenv("COLORTERM" => nothing, "TERM" => "xterm") do
            @test PT._context__detect_color_depth() === :ansi16
        end

        # `NO_COLOR` disables colors unless the IO asks for them explicitly.
        withenv("NO_COLOR" => "1") do
            @test PT.RenderContext(IOBuffer()).color === :none
            @test PT.RenderContext(IOContext(IOBuffer(), :color => true)).color !== :none
        end
    end
end
