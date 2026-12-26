## Description #############################################################################
#
# Tests of the API rules shared by all the elements.
#
############################################################################################

# Every type with a format, used to check the rules that apply to all of them.
const FORMAT_TYPES = (
    PT.PanelFormat,
    PT.HeadingFormat,
    PT.RuleFormat,
    PT.HStackFormat,
    PT.VStackFormat,
    PT.TreeFormat,
    PT.ListFormat,
    PT.KeyValueFormat,
    PT.BadgeFormat,
    PT.BarFormat,
    PT.GaugeFormat,
    PT.SparklineFormat,
    PT.CodeFormat,
    PT.ImageFormat,
    PT.MathFormat,
    PT.MarkdownTextFormat,
    PT.ProgressFormat,
    PT.LogFormat,
)

# Every style type of the package.
const STYLE_TYPES = (
    PT.TextBlockStyle,
    PT.PanelStyle,
    PT.HeadingStyle,
    PT.RuleStyle,
    PT.HStackStyle,
    PT.VStackStyle,
    PT.TreeStyle,
    PT.ListStyle,
    PT.KeyValueStyle,
    PT.BadgeStyle,
    PT.BarStyle,
    PT.GaugeStyle,
    PT.SparklineStyle,
    PT.CodeStyle,
    PT.ImageStyle,
    PT.MathStyle,
    PT.MarkdownTextStyle,
    PT.ProgressStyle,
    PT.LogStyle,
)

@testset "API Rules" verbose = true begin
    @testset "Format and Layout Fields Do Not Collide" begin
        for F in FORMAT_TYPES
            @test isempty(intersect(fieldnames(F), fieldnames(PT.Layout)))
        end
    end

    @testset "Nothing Means Not Set" begin
        for T in (FORMAT_TYPES..., STYLE_TYPES...)
            obj = T()
            @test all(i -> isnothing(getfield(obj, i)), 1:fieldcount(T))
            @test sprint(show, obj) == "$(nameof(T))()"
        end

        # The package defaults of the formats leave nothing unset.
        for F in FORMAT_TYPES
            default = PT.default_element_theme(F)
            @test all(i -> !isnothing(getfield(default, i)), 1:fieldcount(F))
        end
    end

    @testset "Values Are Converted" begin
        # The formats accept any type of string and do not keep the vectors of the user.
        text = SubString("abc", 1, 1)
        @test PT.HeadingFormat(; bar = text).bar === "a"
        @test PT.BadgeFormat(; left_cap = text).left_cap === "a"
        @test PT.BarFormat(; fill = text).fill === "a"
        @test PT.GaugeFormat(; filled = text).filled === "a"
        @test PT.KeyValueFormat(; separator = text).separator === "a"
        @test PT.ListFormat(; marker = text).marker === "a"
        @test PT.MarkdownTextFormat(; quote_bar = text).quote_bar === "a"
        @test PT.LogFormat(; time_unit = text).time_unit === "a"
        @test PT.PanelFormat(; inner_padding = (; left = 1)).inner_padding ==
            PT.Insets(; left = 1)

        labels = [Logging.Info => text]
        @test PT.LogFormat(; level_labels = labels).level_labels == [Logging.Info => "a"]

        columns = [:bar]
        format = PT.ProgressFormat(; columns, spinner_frames = [text], spinner_interval = 1)
        push!(columns, :eta)
        @test format.columns == [:bar]
        @test format.spinner_frames == ["a"]
        @test format.spinner_interval === 1.0
    end

    @testset "Shortcuts Are Lowered" begin
        flat = PT.Panel("x"; width = PT.Fixed(40), border = :double, alignment = :c)
        canonical = PT.Panel(
            "x";
            layout = PT.Layout(; width = PT.Fixed(40), alignment = :c),
            format = PT.PanelFormat(; border = :double),
        )

        @test flat.layout == canonical.layout
        @test flat.format == canonical.format
        @test render_string(flat) == render_string(canonical)
    end

    @testset "Conflicting Keywords" begin
        @test_throws ArgumentError PT.Panel("x"; layout = PT.Layout(), width = PT.Fixed(3))
        @test_throws ArgumentError PT.Panel("x"; format = PT.PanelFormat(), border = :ascii)
        @test_throws ArgumentError PT.Rule(; format = PT.RuleFormat(), line = :ascii)
        @test_throws ArgumentError PT.TextBlock("x"; layout = PT.Layout(), alignment = :c)
        @test_throws ArgumentError PT.HStack("a"; layout = PT.Layout(), gap = 1)
        @test_throws ArgumentError PT.Tree("a"; format = PT.TreeFormat(), indent = 4)

        # Different parts can mix the canonical and the flat forms.
        @test PT.Panel("x"; layout = PT.Layout(), border = :ascii) isa PT.Panel
    end

    @testset "Invalid Keywords and Values" begin
        @test_throws ArgumentError PT.Panel("x"; foo = 1)
        @test_throws ArgumentError PT.TextBlock("x"; border = :ascii)
        @test_throws ArgumentError PT.Panel("x"; border = :wavy)
        @test_throws ArgumentError PT.Rule(; line = :none)
        @test_throws ArgumentError PT.Tree("a"; guides = :dots)
        @test_throws ArgumentError PT.Tree("a"; indent = 1)
        @test_throws ArgumentError PT.List(["a"]; marker = :dash)
        @test_throws ArgumentError PT.KeyValue(["a" => 1]; key_alignment = :c)
        @test_throws ArgumentError PT.Gauge(0.5; filled = "ab")
        @test_throws ArgumentError PT.Bar(["a" => "b"])
        @test_throws ArgumentError PT.Grid(["a" "b"]; columns = [PT.Fit()])
        @test_throws ArgumentError PT.Table([1 2]; display_size = (1, 1))

        # The message lists the valid values.
        err = try
            PT.Panel("x"; border = :wavy)
        catch e
            e
        end

        @test occursin(":rounded, :single, :double, :thick, :ascii, :none", err.msg)
    end

    @testset "Any Number of Children" begin
        # The number of children must never select another constructor.
        for n in 0:6
            children = ["c$k" for k in 1:n]

            @test length(PT.HStack(children...).content) == n
            @test length(PT.VStack(children...).content) == n
            @test length(PT.HStack(PT.Rule.(children)...).content) == n
        end

        @test render_string(PT.HStack("a", "b", "c", "d"; gap = 1)) == "a b c d\n"
        @test render_string(PT.VStack("a", "b", "c", "d")) == "a\nb\nc\nd\n"
        @test render_string(PT.HStack()) == ""
    end

    @testset "Content Conversion" begin
        @test PT.element("text") isa PT.TextBlock
        @test PT.element(PT.Rule()) isa PT.Rule
        @test PT.Panel("text").content isa PT.TextBlock
        @test PT.Panel(styled"{red:text}").content isa PT.TextBlock

        @test_throws ArgumentError PT.element(42)
        @test_throws ArgumentError PT.Panel(42)
        @test_throws ArgumentError PT.VStack("a", 1.5)
        @test_throws ArgumentError pretty_terminal(String, 42)

        # A type with a conversion can be used as content everywhere.
        @test PT.Panel(Temperature(21.5)).content isa PT.TextBlock
        @test render_string(Temperature(21.5)) == "21.5 °C\n"
        @test render_string(PT.KeyValue(["T" => Temperature(21.5)])) == "T: 21.5 °C\n"
    end

    @testset "Third-Party Element" begin
        # The element implements only the content area and inherits the layout handling.
        @test render_string(Stars(3)) == "★★★\n"
        @test render_string(Stars(3; padding = (; left = 2))) == "  ★★★\n"
        @test render_string(Stars(3; width = PT.Fixed(7), alignment = :r)) == "    ★★★\n"
        @test render_string(Stars(3; width = PT.Fixed(7), alignment = :c)) == "  ★★★\n"
        @test render_string(Stars(9; width = PT.Fixed(4))) == "★★★★\n"
        @test render_string(Stars(9; width = PT.Fixed(4), overflow = :ellipsis)) == "★★★…\n"
        @test render_string(PT.Panel(Stars(2))) == "╭────╮\n│ ★★ │\n╰────╯\n"
        @test render_string(Stars(2; margin = (; top = 1, left = 1))) == "\n ★★\n"
    end
end
