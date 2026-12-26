## Description #############################################################################
#
# Tests of the core types.
#
############################################################################################

@testset "Types" verbose = true begin
    @testset "Sizes" begin
        @test PT.Fixed(3).value == 3
        @test PT.Fill().weight == 1
        @test PT.Fill(2).weight == 2
        @test PT.Fraction(1 // 3).value == 1 // 3
        @test PT.Fraction(0.5).value == 1 // 2
        @test PT.Fraction(1).value == 1 // 1

        @test_throws ArgumentError PT.Fixed(-1)
        @test_throws ArgumentError PT.Fill(0)
        @test_throws ArgumentError PT.Fraction(0)
        @test_throws ArgumentError PT.Fraction(3 // 2)
    end

    @testset "Insets" begin
        @test PT.Insets() == PT.Insets(; top = 0, right = 0, bottom = 0, left = 0)
        @test PT.Layout(; padding = (; left = 2)).padding == PT.Insets(; left = 2)
        @test PT.Layout(; margin = (; top = 1, bottom = 3)).margin ==
            PT.Insets(; top = 1, bottom = 3)

        @test_throws ArgumentError PT.Insets(; left = -1)
        @test_throws ArgumentError PT.Layout(; padding = 1)
        @test_throws ArgumentError PT.Layout(; padding = (1, 2))
        @test_throws ArgumentError PT.Layout(; padding = (; horizontal = 1))
    end

    @testset "Layout" begin
        layout = PT.Layout()

        @test isnothing(layout.width)
        @test isnothing(layout.height)
        @test isnothing(layout.overflow)
        @test layout.alignment === :l
        @test layout.vertical_alignment === :t
        @test PT.Layout().gap == (; rows = 0, columns = 0)
        @test PT.Layout(; gap = 2).gap == (; rows = 2, columns = 2)
        @test PT.Layout(; gap = (; rows = 1, columns = 2)).gap == (; rows = 1, columns = 2)
        @test PT.Layout(; gap = (; columns = 3)).gap == (; rows = 0, columns = 3)
        @test_throws ArgumentError PT.Layout(; gap = (1, 2))
        @test_throws ArgumentError PT.Layout(; gap = (; lines = 1))
        @test_throws ArgumentError PT.Layout(; padding = (; top = 1, lines = 1))
        @test_throws ArgumentError PT.Layout(; gap = (; rows = -1))

        @test_throws ArgumentError PT.Layout(; alignment = :x)
        @test_throws ArgumentError PT.Layout(; vertical_alignment = :l)
        @test_throws ArgumentError PT.Layout(; overflow = :hide)
        @test_throws ArgumentError PT.Layout(; min_width = 5, max_width = 2)
        @test_throws ArgumentError PT.Layout(; min_height = 5, max_height = 2)
        @test_throws ArgumentError PT.Layout(; gap = -1)

        # A value of the wrong type is reported with the name of its keyword.
        for (name, value) in (:width => 3, :min_height => 1.5, :alignment => "l")
            err = try
                PT.Layout(; (name => value,)...)
            catch e
                e
            end

            @test err isa TypeError
            @test occursin("keyword argument $name", sprint(showerror, err))
            @test_throws TypeError PT.Panel("x"; (name => value,)...)
        end

        # The error must list the valid values.
        err = try
            PT.Layout(; alignment = :x)
        catch e
            e
        end

        @test occursin(":l, :c, :r", err.msg)
    end

    @testset "Measurement and Block" begin
        m = PT.Measurement(5, 3)
        @test (m.minimum, m.maximum) == (5, 5)
        @test PT.Measurement(-2, 4).minimum == 0

        # The constructor enforces the rectangle invariant.
        block = PT.RenderedBlock(["a", "bcd", "日本"])
        @test block.width == 4
        @test all(l -> textwidth(l) == 4, block.lines)

        block = PT.RenderedBlock(["abcdef", "x"], 3)
        @test [String(l) for l in block.lines] == ["abc", "x  "]
    end

    @testset "Accessors" begin
        el = PT.Panel("x")

        @test PT.content(el) isa PT.TextBlock
        @test PT.layout(el) isa PT.Layout
        @test PT.format(el) isa PT.PanelFormat
        @test PT.style(el) isa PT.PanelStyle
    end
end
