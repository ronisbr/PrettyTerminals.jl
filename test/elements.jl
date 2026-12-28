## Description #############################################################################
#
# Reference tests of the elements. Each element is rendered without colors and compared
# with the stored output. Run the tests with the environment variable
# `PRETTY_TERMINALS_UPDATE_REFERENCES=true` to rewrite the reference files.
#
############################################################################################

# Text long enough to be wrapped in the test display.
const LOREM = "The quick brown fox jumps over the lazy dog. "^3

# Tree used by several tests.
const SAMPLE_TREE = PT.TreeNode(
    "src",
    [
        PT.TreeNode("text", ["wrap.jl", "crop.jl"]),
        PT.TreeNode(PT.Panel("multi\nline"), ["leaf"]),
        "types.jl",
    ],
)

# Markdown document that covers the supported constructs.
const SAMPLE_MARKDOWN = """
# Title

Some *emphasized* and **strong** text with `code` and a [link](https://julialang.org). This paragraph is long enough to wrap.

## Section

- one
- two
  - nested

1. first
2. second

> A quote that
> spans lines.

```julia
f(x) = 2x
```

| a | b |
|:--|--:|
| 1 | 2 |

---

!!! note
    Take care.
"""

@testset "Elements" verbose = true begin
    @testset "TextBlock" begin
        test_reference("text_block__wrap", PT.TextBlock(LOREM))
        test_reference(
            "text_block__wrap_narrow", PT.TextBlock(LOREM); display_size = (24, 23)
        )
        test_reference(
            "text_block__right", PT.TextBlock(LOREM; width = PT.Fixed(30), alignment = :r)
        )
        test_reference(
            "text_block__center", PT.TextBlock(LOREM; width = PT.Fixed(30), alignment = :c)
        )
        test_reference("text_block__crop", PT.TextBlock(LOREM; overflow = :crop))
        test_reference("text_block__ellipsis", PT.TextBlock(LOREM; overflow = :ellipsis))
        test_reference(
            "text_block__ellipsis_ascii",
            PT.TextBlock(LOREM; overflow = :ellipsis);
            unicode = false,
        )
        test_reference(
            "text_block__multiline", PT.TextBlock("First\n\n日本語 wide\n\tTabbed")
        )
        test_reference(
            "text_block__box",
            PT.TextBlock(
                "Box";
                width = PT.Fixed(11),
                height = PT.Fixed(3),
                alignment = :c,
                vertical_alignment = :m,
                margin = (; top = 1, left = 2),
            ),
        )
    end

    @testset "Panel" begin
        test_reference("panel__default", PT.Panel("Hello"))
        test_reference("panel__ascii", PT.Panel("Hello"; title = "T"); unicode = false)
        test_reference(
            "panel__inner_padding",
            PT.Panel("Hello"; inner_padding = (; top = 1, bottom = 1, left = 3, right = 3)),
        )
        test_reference("panel__layout_padding", PT.Panel("Hello"; padding = (; left = 4)))
        test_reference("panel__wrap", PT.Panel(LOREM; title = "Wrap"))
        test_reference(
            "panel__fill",
            PT.Panel("Hello"; width = PT.Fill(1), alignment = :c, title = "Fill"),
        )
        test_reference(
            "panel__tall", PT.Panel("Hello"; height = PT.Fixed(5), vertical_alignment = :b)
        )
        test_reference(
            "panel__nested",
            PT.Panel(PT.Panel("Inner"; title = "In"); title = "Out", border = :double),
        )
        test_reference(
            "panel__long_title",
            PT.Panel("x"; title = "A very long title", width = PT.Fixed(14)),
        )
        test_reference(
            "panel__narrow", PT.Panel(LOREM; title = "Narrow"); display_size = (24, 12)
        )

        for border in (:rounded, :single, :double, :thick, :ascii, :none)
            test_reference(
                "panel__border_$border",
                PT.Panel(
                    "Hello"; title = "Title", subtitle = "Sub", width = PT.Fixed(30), border
                ),
            )
        end

        for alignment in (:l, :c, :r)
            test_reference(
                "panel__titles_$alignment",
                PT.Panel(
                    "Hello";
                    title = "Title",
                    subtitle = "Sub",
                    width = PT.Fixed(30),
                    title_alignment = alignment,
                    subtitle_alignment = alignment,
                ),
            )
        end
    end

    @testset "Heading" begin
        test_reference("heading__plain", PT.Heading("Orbit propagator"))
        test_reference("heading__bar", PT.Heading("Orbit propagator"; bar = "█"))
        test_reference(
            "heading__underline", PT.Heading("Orbit propagator"; underline = :double)
        )
        test_reference(
            "heading__bar_underline",
            PT.Heading("Orbit propagator"; bar = "▌", underline = :single),
        )
        test_reference("heading__rule", PT.Heading("Orbit propagator"; rule = :thick))
        test_reference(
            "heading__wrapped",
            PT.Heading("A long heading that wraps"; bar = "▎", underline = :thick);
            display_size = (24, 16),
        )
        test_reference(
            "heading__ascii",
            PT.VStack(
                PT.Heading("One"; bar = "█", underline = :double),
                PT.Heading("Two"; bar = "▌", underline = :single),
                PT.Heading("Three"; rule = :double),
            );
            unicode = false,
        )

        style = PT.HeadingStyle(;
            text = Face(; foreground = :blue),
            bar  = Face(; foreground = :red),
            line = Face(; foreground = :green),
        )

        test_reference(
            "heading__color",
            PT.Heading("Orbit"; bar = "█", underline = :single, style);
            color = true,
        )

        # A background covers the inner padding and the whole width of the element.
        band = PT.HeadingStyle(; background = Face(; background = :blue))

        test_reference(
            "heading__band",
            PT.Heading(
                "Orbit";
                width = PT.Fixed(20),
                inner_padding = (; left = 2, top = 1, bottom = 1),
                style = band,
            );
            color = true,
        )
        test_reference(
            "heading__band_center",
            PT.Heading("Orbit"; width = PT.Fixed(21), alignment = :c, style = band);
            color = true,
        )
        test_reference(
            "heading__band_right",
            PT.Heading(
                "Orbit";
                width = PT.Fixed(20),
                alignment = :r,
                inner_padding = (; right = 2),
                style = band,
            );
            color = true,
        )
        test_reference(
            "heading__band_fit",
            PT.Heading("Orbit"; inner_padding = (; left = 1, right = 1), style = band);
            color = true,
        )
        test_reference(
            "heading__inner_padding",
            PT.Heading("Orbit"; underline = :single, inner_padding = (; left = 2, top = 1)),
        )

        # A theme sets the shapes, and the element has precedence.
        theme = PT.Theme(; heading_format = PT.HeadingFormat(; underline = :thick))

        test_reference("heading__theme", PT.Heading("Orbit"); theme)
        test_reference(
            "heading__theme_override", PT.Heading("Orbit"; underline = :none); theme
        )

        @test PT.default_width(PT.Heading("x")) == PT.Fit()
        @test PT.default_width(PT.Heading("x"; rule = :single)) == PT.Fill(1)
        @test_throws ArgumentError PT.Heading("x"; underline = :wavy)
        @test_throws ArgumentError PT.Heading("x"; rule = :wavy)
    end

    @testset "Rule and Spacer" begin
        test_reference("rule__plain", PT.Rule())
        test_reference("rule__title", PT.Rule("Orbit"))
        test_reference(
            "rule__left_double", PT.Rule("Orbit"; line = :double, title_alignment = :l)
        )
        test_reference(
            "rule__right_thick", PT.Rule("Orbit"; line = :thick, title_alignment = :r)
        )
        test_reference(
            "spacer__gap", PT.HStack("left", PT.Spacer(; width = PT.Fixed(3)), "right")
        )
        test_reference("spacer__empty", PT.HStack("left", PT.Spacer(), "right"))
        test_reference("rule__ascii", PT.Rule("Orbit"); unicode = false)
        test_reference("rule__fixed", PT.Rule("A long title here"; width = PT.Fixed(12)))
        test_reference(
            "spacer__lines",
            PT.VStack(
                "a",
                PT.Spacer(),
                "b",
                PT.Spacer(; height = PT.Fixed(2)),
                "c",
                PT.Spacer(; height = PT.Fixed(1)),
                "d",
            ),
        )
        test_reference(
            "spacer__flexible",
            PT.HStack("left", PT.Spacer(; width = PT.Fill()), "right"; width = PT.Fill(1)),
        )
    end

    @testset "Stacks" begin
        a = PT.Panel("A\nB\nC")
        b = PT.Panel("b")

        test_reference("hstack__default", PT.HStack(a, b))
        test_reference("hstack__gap", PT.HStack(a, b; gap = 3))
        test_reference("hstack__divider", PT.HStack(a, b; gap = 3, divider = :single))
        test_reference(
            "hstack__divider_ascii", PT.HStack(a, b; divider = :double); unicode = false
        )
        test_reference("hstack__cross_middle", PT.HStack(a, b; cross_alignment = :m))
        test_reference("hstack__cross_bottom", PT.HStack(a, b; cross_alignment = :b))
        test_reference("hstack__stretch", PT.HStack(a, PT.Panel("b"; height = PT.Fill(1))))
        test_reference(
            "hstack__sizes",
            PT.HStack(
                PT.Panel("fixed"; width = PT.Fixed(11)),
                PT.Panel("one"; width = PT.Fill(1)),
                PT.Panel("two"; width = PT.Fill(2)),
                PT.Panel("fit");
                width = PT.Fill(1),
                gap = 1,
            ),
        )
        test_reference(
            "hstack__fraction",
            PT.HStack(
                PT.Panel("quarter"; width = PT.Fraction(1 // 4)),
                PT.Panel("rest"; width = PT.Fill(1));
                width = PT.Fill(1),
            ),
        )
        test_reference("hstack__shrink", PT.HStack(PT.Panel(LOREM), PT.Panel(LOREM)))
        test_reference(
            "hstack__overflow",
            PT.HStack(
                PT.Panel("x"; width = PT.Fixed(40)), PT.Panel("y"; width = PT.Fixed(40))
            ),
        )

        test_reference("vstack__default", PT.VStack("first", a, "last"))
        test_reference("vstack__gap", PT.VStack("first", b, "last"; gap = 1))
        test_reference("vstack__divider", PT.VStack("first", b, "last"; divider = :single))
        test_reference(
            "vstack__cross_center", PT.VStack("a long first line", b; cross_alignment = :c)
        )
        test_reference(
            "vstack__cross_right", PT.VStack("a long first line", b; cross_alignment = :r)
        )
        test_reference(
            "vstack__fill", PT.VStack(PT.Rule("Top"), "text"; width = PT.Fill(1))
        )
        test_reference("vstack__fit", PT.VStack(PT.Rule("Top"), "some text below"))
        test_reference(
            "vstack__fill_height",
            PT.VStack(
                "top",
                PT.Panel("grows"; height = PT.Fill(1)),
                "bottom";
                height = PT.Fixed(8),
            ),
        )
        test_reference(
            "stacks__nested",
            PT.VStack(
                PT.Rule("Orbit"),
                PT.HStack(a, PT.VStack("x", b); gap = 2),
                PT.Grid(["a" "b"; "c" "d"]; gap = (; columns = 1));
                width = PT.Fill(1),
            ),
        )
    end

    @testset "Grid" begin
        test_reference("grid__default", PT.Grid(["a" PT.Panel("b"); PT.Panel("c\nd") "d"]))
        test_reference(
            "grid__gap",
            PT.Grid(
                ["a" PT.Panel("b"); PT.Panel("c\nd") "d"]; gap = (; rows = 1, columns = 3)
            ),
        )
        test_reference(
            "grid__columns",
            PT.Grid(
                ["a" "b" "c"; "dd" "ee" "ff"];
                columns = [PT.Fixed(10), PT.Fill(1), PT.Fit()],
                width = PT.Fill(1),
            ),
        )
        test_reference(
            "grid__stretch",
            PT.Grid(
                [
                    PT.Panel("1\n2\n3") PT.Panel(
                        "x"; height = PT.Fill(1), width = PT.Fill(1)
                    )
                ];
                columns = [PT.Fit(), PT.Fixed(12)],
            ),
        )
    end

    @testset "Tree" begin
        test_reference("tree__default", PT.Tree(SAMPLE_TREE))
        test_reference("tree__ascii", PT.Tree(SAMPLE_TREE); unicode = false)
        test_reference(
            "tree__rounded_indent", PT.Tree(SAMPLE_TREE; guides = :rounded, indent = 4)
        )
        test_reference(
            "tree__thick", PT.Tree(SAMPLE_TREE; format = PT.TreeFormat(; guides = :thick))
        )
        test_reference(
            "tree__double", PT.Tree(SAMPLE_TREE; format = PT.TreeFormat(; guides = :double))
        )
        test_reference("tree__leaf", PT.Tree("alone"))
        test_reference(
            "tree__wrap",
            PT.Tree(PT.TreeNode("root", [PT.TreeNode("child", [LOREM])]));
            display_size = (24, 30),
        )
    end

    @testset "List" begin
        items = ["First", LOREM, ["Nested a", "Nested b", ["Deep"]], "Third"]

        test_reference("list__bullet", PT.List(items))
        test_reference("list__bullet_ascii", PT.List(items); unicode = false)
        test_reference("list__number", PT.List(items; marker = :number))
        test_reference("list__alpha", PT.List(string.(1:28); marker = :alpha))
        test_reference(
            "list__hierarchical",
            PT.List(
                ["a", "b", ["b1", "b2", ["deep"], "b3"], "c", [["x"]]]; marker = :number
            ),
        )
        test_reference(
            "list__mixed", PT.List(["a", PT.List(["x", "y"]), "b"]; marker = :number)
        )
        test_reference("list__roman", PT.List(string.(1:12); marker = :roman))
        test_reference("list__custom", PT.List(["a", "b"]; marker = "->"))
        test_reference(
            "list__elements",
            PT.List([
                PT.Panel("boxed"), PT.Badge("tag"; format = PT.badge_format__brackets)
            ]),
        )
    end

    @testset "KeyValue and Badge" begin
        pairs = ["t" => 120.0, "step" => 0.5, "altitude" => "700 km", "orbit" => :sso]

        test_reference("key_value__default", PT.KeyValue(pairs))
        test_reference("key_value__right", PT.KeyValue(pairs; key_alignment = :r))
        test_reference(
            "key_value__separator", PT.KeyValue(pairs; separator = " =", key_alignment = :r)
        )
        test_reference(
            "key_value__named_tuple", PT.KeyValue((; a = 1, long_key = [1, 2, 3]))
        )
        test_reference(
            "key_value__nested",
            PT.KeyValue([
                "text" => LOREM, "panel" => PT.Panel("x"), "more" => PT.KeyValue(["k" => 1])
            ]),
        )
        test_reference("badge__default", PT.Badge("PASS"))
        test_reference(
            "badge__brackets", PT.Badge("PASS"; format = PT.badge_format__brackets)
        )
        test_reference(
            "badge__custom",
            PT.Badge("PASS"; left_cap = "<", right_cap = ">", inner_padding = 2),
        )
    end

    @testset "Table" begin
        data = [1 2.5 "abc"; 3 4 "long text here"]

        test_reference("table__default", PT.Table(data; column_labels = ["a", "b", "c"]))
        test_reference("table__ascii", PT.Table(data); unicode = false)

        # The format and the style of the text backend are used as given.
        text_format = PT.PrettyTables.TextTableFormat(;
            vertical_line_at_beginning = false, vertical_line_after_data_columns = false
        )
        text_style = PT.PrettyTables.TextTableStyle(;
            first_line_column_label = Face(; foreground = :blue)
        )

        test_reference(
            "table__text_backend",
            PT.Table(
                data;
                column_labels = ["a", "b", "c"],
                format = text_format,
                style = text_style,
            );
            color = true,
        )

        test_reference("table__cropped", PT.Table(reshape(collect(1:36), 3, 12) .* 1001))
        test_reference(
            "table__panel",
            PT.Panel(PT.Table(reshape(collect(1:36), 3, 12) .* 1001); title = "Table"),
        )
        test_reference(
            "table__hstack", PT.HStack(PT.Table([1 2; 3 4]), PT.Panel("side"); gap = 1)
        )
        test_reference(
            "table__options",
            PT.Table(
                data;
                alignment = :l,
                show_column_labels = false,
                layout = PT.Layout(; padding = (; left = 2)),
            ),
        )
    end

    @testset "Charts" begin
        data = ["x" => 3.2, "yy" => 1.5, "z" => 4, "neg" => -1]

        test_reference("bar__default", PT.Bar(data))
        test_reference("bar__ascii", PT.Bar(data); unicode = false)
        test_reference(
            "bar__fixed", PT.Bar(data; width = PT.Fixed(30), show_values = false)
        )
        test_reference("bar__maximum", PT.Bar(data; maximum = 8, width = PT.Fill(1)))
        test_reference("gauge__default", PT.Gauge(0.58))
        test_reference("gauge__label", PT.Gauge(0.58; label = "Disk", width = PT.Fixed(40)))
        test_reference(
            "gauge__ascii", PT.Gauge(0.58; width = PT.Fixed(40)); unicode = false
        )
        test_reference(
            "gauge__blocks",
            PT.Gauge(
                0.25;
                filled = "█",
                track = "░",
                track_start = "░",
                width = PT.Fixed(20),
                show_percentage = false,
            ),
        )
        test_reference(
            "gauge__limits",
            PT.VStack(
                PT.Gauge(0), PT.Gauge(1), PT.Gauge(7), PT.Gauge(NaN); width = PT.Fixed(20)
            ),
        )
        test_reference("sparkline__default", PT.Sparkline([1, 3, 2, 5, 8, 4, 6, NaN, 2]))
        test_reference("sparkline__resampled", PT.Sparkline(sin.(0:0.05:10)))
        test_reference(
            "sparkline__ascii", PT.Sparkline([1, 3, 2, 5, 8, 4, 6]); unicode = false
        )
        test_reference("sparkline__flat", PT.Sparkline([2, 2, 2]))
    end

    @testset "Code" begin
        source =
            "function f(x::Int)\n\t# A comment\n    return 2x + 1 + " *
            "very_long_function_name(x, x, x, x, x, x, x, x, x, x, x, x)\nend"

        test_reference("code__default", PT.Code(source))
        test_reference(
            "code__julia_numbers", PT.Code(source; language = "julia", line_numbers = true)
        )
        test_reference(
            "code__wrap",
            PT.Code(source; overflow = :wrap, width = PT.Fixed(30), line_numbers = true),
        )
        test_reference("code__crop", PT.Code(source; overflow = :crop, tab_width = 2))
    end

    @testset "Code Highlighting" begin
        # Return the text of `source` that has each face, as `face => text`, and check that
        # the highlighting does not change the source.
        function marks(source, language; syntax = (;))
            code = PT.Code(source; language)
            line = PT._styled(PT._code__highlight(code, syntax))

            @test PT._plain(line) == source

            names    = (:repl_prompt_julia, :julia_keyword, :julia_number, :julia_comment)
            selected = filter(a -> a.value isa Face || a.value in names, PT.annotations(line))

            return [a.value => String(codeunits(source)[a.region]) for a in selected]
        end

        prompt = :repl_prompt_julia => "julia> "

        # The commands of a session are highlighted, but not their outputs.
        @test marks("julia> 1 # é\n2\n\njulia> 3\nfor 4", "julia-repl") == [
            prompt,
            :julia_number => "1",
            :julia_comment => "# é",
            prompt,
            :julia_number => "3",
        ]

        # A command goes on until it is complete, even with blank lines.
        @test marks("julia> for i in v\n\n       end\nfor", "julia-repl") == [
            prompt, :julia_keyword => "for", :julia_keyword => "in", :julia_keyword => "end"
        ]

        # All the statements of a line are part of the command.
        @test marks("julia> 1; 2\n3", "julia-repl") ==
            [prompt, :julia_number => "1", :julia_number => "2"]

        # Only the first line of a command with an error, or without an end, is highlighted.
        @test marks("julia> f(1\nERROR: 2", "julia-repl") == [prompt, :julia_number => "1"]
        @test marks("julia> f(1", "julia-repl") == [prompt, :julia_number => "1"]
        @test marks("julia> 1)\n2", "julia-repl") == [prompt, :julia_number => "1"]

        # A documentation test can be a session or a script, and can have options.
        @test marks("julia> 1\n2", "jldoctest") == [prompt, :julia_number => "1"]
        @test marks("1\n\n# output\n\n2", "jldoctest a; setup = :(b = 1)") ==
            [:julia_number => "1"]
        @test marks("1\n2", "jldoctest") == [:julia_number => "1", :julia_number => "2"]

        # Other languages are not highlighted.
        @test isempty(marks("julia> 1", "python"))
        @test isempty(marks("julia> 1", nothing))
        @test isempty(marks("", "julia-repl"))

        # A face also replaces those that inherit from it in Julia, and the more specific
        # one has precedence.
        red    = Face(; foreground = :red)
        blue   = Face(; foreground = :blue)
        syntax = (; julia_string = red, julia_char_delim = blue)

        @test marks("'a'", "julia"; syntax) == [blue => "'", red => "a", blue => "'"]
        @test marks("\"a\"", "julia"; syntax) == [red => "\"", red => "a", red => "\""]

        # The names are kept if they are not replaced; hence, the colors that the user
        # configured in Julia are applied when the element is written.
        code = PT.Code("f(1)"; language = "julia")

        output = PT.StyledStrings.withfaces(:julia_number => red) do
            render_string(code; color = true)
        end

        @test output == "f(\e[31m1\e[39m)\n"

        # The faces of the element are merged with those of the theme.
        theme = PT.Theme(; code_style = PT.CodeStyle(; syntax = (; julia_number = red)))
        style = PT.CodeStyle(; syntax = (; julia_funcall = blue))
        code  = PT.Code("f(1)"; language = "julia", style)

        @test render_string(code; theme, color = true) == "\e[34mf\e[39m(\e[31m1\e[39m)\n"

        @test_throws ArgumentError PT.CodeStyle(; syntax = (; julia_number = :red))

        session = "julia> f(x) = \"a\"; # one\n\njulia> f(1)\n\"a\""

        test_reference(
            "styled__code_repl", PT.Code(session; language = "julia-repl"); color = true
        )
        test_reference(
            "styled__code_repl_nano",
            PT.Code(session; language = "julia-repl");
            color = true,
            theme = PT.theme__nano(),
        )
    end

    @testset "MarkdownText" begin
        # A block of Julia code that is not valid, such as a table in a docstring, is
        # shown as a block without a language: no highlighting and no title.
        table = "```julia\n| Group #1 | Group #2 |\n```"
        plain = "```\n| Group #1 | Group #2 |\n```"

        @test render_string(PT.MarkdownText(table); color = true) ==
            render_string(PT.MarkdownText(plain); color = true)

        valid = render_string(PT.MarkdownText("```julia\nx = 1 # one\n```"))

        @test occursin("julia", valid)
        @test PT._markdown__is_julia("f(x) = 2x # comment\ng(x) = 1")
        @test !PT._markdown__is_julia("│ Group #1 │")
        @test !PT._markdown__is_julia("f(x")

        test_reference("markdown__document", PT.MarkdownText(SAMPLE_MARKDOWN))
        test_reference("markdown__ascii", PT.MarkdownText(SAMPLE_MARKDOWN); unicode = false)
        test_reference(
            "markdown__narrow", PT.MarkdownText(SAMPLE_MARKDOWN); display_size = (24, 30)
        )
        test_reference(
            "markdown__panel",
            PT.Panel(PT.MarkdownText("# T\n\n> quote\n\ntext"); title = "md"),
        )
        test_reference(
            "markdown__heading_line",
            PT.MarkdownText(
                "# Title\n\ntext below the heading"; headings = ((; rule = :thick),)
            ),
        )

        # Bars of the headings, which can be replaced by lines or removed.
        headings = "# One\n\ntext\n\n## Two\n\ntext\n\n### Three\n\n# A long heading that wraps"

        test_reference("markdown__headings", PT.MarkdownText(headings))
        test_reference(
            "markdown__headings_ascii",
            PT.MarkdownText(headings);
            unicode = false,
            display_size = (24, 20),
        )
        test_reference(
            "markdown__headings_custom",
            PT.MarkdownText(
                headings;
                headings = ((; bar = ""), (; underline = :thick), (; underline = :single)),
            ),
        )
        test_reference(
            "markdown__headings_none",
            PT.MarkdownText(
                headings; headings = ((; bar = ""), (; bar = ""), (; bar = ""))
            ),
        )
        test_reference(
            "markdown__headings_lines",
            PT.MarkdownText(
                headings;
                headings = (
                    (; bar = "", underline = :double),
                    (; bar = "", underline = :single),
                    (; bar = ""),
                ),
            ),
        )
        @test_throws MethodError PT.MarkdownTextFormat(; headings = (:double, :single))

        # Width of the panels of the code blocks and of the admonitions, also when they
        # are nested in lists and quotes.
        boxes = """
        A paragraph that is wider than the boxes below.

        ```julia
        x = 1
        ```

        !!! note
            Short note.

        - item

          ```
          y = 2
          ```

        > ```
        > z = 3
        > ```
        """

        # Keywords of the elements of the blocks.
        fixed = (; width = PT.Fixed(30))

        test_reference(
            "markdown__code_panel_fill",
            PT.MarkdownText(boxes; code_panel = (; width = PT.Fill())),
        )
        test_reference(
            "markdown__panels_fixed",
            PT.MarkdownText(boxes; code_panel = fixed, admonition = fixed),
        )
        test_reference(
            "markdown__admonition_fill",
            PT.MarkdownText(
                boxes;
                admonition = (; width = PT.Fill(), border = :thick),
                width = PT.Fixed(60),
            ),
        )
        test_reference(
            "markdown__code_keywords",
            PT.MarkdownText(
                boxes; code = (; line_numbers = true), code_panel = (; border = :double)
            ),
        )

        blocks = "- a\n- b\n\n1. a\n2. b\n\n> quote\n\n---\n\n| A | B |\n|:--|:--|\n| 1 | 2 |"

        test_reference(
            "markdown__block_keywords",
            PT.MarkdownText(
                blocks;
                bullet_list   = (; marker = "->"),
                numbered_list = (; marker = :alpha),
                block_quote   = (; margin = (; left = 4)),
                rule          = (; line = :double),
                table         = (; alignment = :c),
            ),
        )

        # Language of the code blocks. A title in the keywords of the panel has precedence.
        test_reference(
            "markdown__code_language_bottom",
            PT.MarkdownText(boxes; code_language = :bottom, code_panel = fixed),
        )
        test_reference(
            "markdown__code_language_none", PT.MarkdownText(boxes; code_language = :none)
        )
        test_reference(
            "markdown__code_title_bottom",
            PT.MarkdownText(
                boxes; code_language = :bottom, code_panel = (; title = "Code", fixed...)
            ),
        )
        test_reference(
            "markdown__code_title_top",
            PT.MarkdownText(boxes; code_panel = (; title = "Code", fixed...)),
        )
        @test_throws ArgumentError PT.MarkdownTextFormat(; code_language = :left)
        @test_throws MethodError PT.MarkdownTextFormat(; code_panel = "wide")

        # The keywords of the element are merged with those of the theme, which are merged
        # with the defaults.
        theme = PT.Theme(;
            markdown_text_format = PT.MarkdownTextFormat(;
                code_panel = (; width = PT.Fixed(24), border = :double)
            ),
        )

        test_reference("markdown__code_panel_theme", PT.MarkdownText(boxes); theme)
        test_reference(
            "markdown__code_panel_merged",
            PT.MarkdownText(boxes; code_panel = (; width = PT.Fixed(30)));
            theme,
        )

        # A panel without border and with a background covers its inner padding.
        background = PT.PanelStyle(; background = Face(; background = :blue))

        test_reference(
            "markdown__code_background",
            PT.MarkdownText(
                "text\n\n```\nx = 1\n```";
                code_panel = (; border = :none, width = PT.Fixed(12), style = background),
            );
            color = true,
        )
    end

    @testset "LogRecord" begin
        # Values that fill the width take their natural width.
        test_reference(
            "log__filling_values",
            PT.LogRecord(
                :info,
                "Values",
                [
                    "rule" => PT.Rule("Title"),
                    "panel" => PT.Panel("text"; width = PT.Fill()),
                    "progress" => PT.ProgressLine(; count = 1, total = 2),
                ],
            ),
        )

        # Records that share the vector of pairs are not mixed up.
        record = PT.LogRecord(:info, "first", ["k" => 1])

        other = PT.LogRecord(
            PT._styled("the second"),
            record.layout,
            record.format,
            record.style,
            record.level,
            record.pairs,
            nothing,
            nothing,
        )

        @test render_string(PT.VStack(record, other)) ==
            render_string(record) * render_string(other)

        # The lines of a value are not wrapped if they fit.
        test_reference("log__multiline", PT.LogRecord(:info, "", ["t" => "two\nlines"]))

        time  = DateTime(2026, 1, 1, 12, 0, 1)
        pairs = Pair{String, Any}["wheel" => 3, "speed" => "6000 rpm"]
        push!(pairs, "multi" => "a\nb", "el" => PT.Panel("x"))
        sourced = PT.LogFormat(; show_source = true)

        test_reference(
            "log__tree",
            PT.LogRecord(:info, "Propagation started", (; orbit = :sso, step = 0.5); time),
        )
        test_reference(
            "log__tree_ascii",
            PT.LogRecord(:info, "Propagation started", (; orbit = :sso, step = 0.5); time);
            unicode = false,
        )
        test_reference(
            "log__simulation_time",
            PT.LogRecord(:warn, "Eclipse entry", ["t" => 1432.0]; time = 1432.0),
        )
        test_reference(
            "log__values",
            PT.LogRecord(
                :error,
                "Wheel saturation",
                pairs;
                time,
                source = "Main sim.jl:12",
                format = sourced,
            ),
        )
        test_reference("log__no_pairs", PT.LogRecord(:debug, "Plain"; time))
        test_reference("log__no_time", PT.LogRecord(:info, "No time", ["a" => 1]))
        test_reference("log__wrap", PT.LogRecord(:info, LOREM, ["text" => LOREM]; time))
        test_reference(
            "log__inline",
            PT.LogRecord(
                :info,
                LOREM,
                (; a = 1, b = "two", c = [1, 2, 3]);
                time,
                arrangement = :inline,
            ),
        )
        test_reference(
            "log__columns",
            PT.LogRecord(
                :debug,
                "Columns",
                Dict("a" => 1);
                time,
                source = "Main sim.jl:12",
                format = PT.log_format__columns,
            ),
        )
        test_reference(
            "log__custom_level",
            PT.LogRecord(
                LogLevel(5),
                "Custom";
                time,
                format = PT.LogFormat(; level_labels = [LogLevel(5) => "NOTE"]),
            ),
        )
        test_reference(
            "log__hidden_parts",
            PT.LogRecord(
                :info, "Bare", ["k" => 1]; time, show_time = false, show_level = false
            ),
        )
        test_reference(
            "log__time_format",
            PT.LogRecord(
                :info,
                "Dated";
                time,
                format = PT.LogFormat(; time_format = "yyyy-mm-dd HH:MM"),
            ),
        )
        test_reference(
            "log__view",
            PT.Panel(
                PT.LogView(
                    [PT.LogRecord(:info, "Step $k done", (; k); time) for k in 1:6];
                    height = PT.Fixed(5),
                );
                title = "Log",
                width = PT.Fixed(40),
            ),
        )

        @test_throws ArgumentError PT.LogRecord(:fatal, "x")

        # Keywords are layout and format fields, never key-value pairs.
        @test_throws ArgumentError PT.LogRecord(:info, "x"; orbit = :sso)
        @test_throws ArgumentError PT.LogRecord(
            :info, "x"; format = PT.LogFormat(), arrangement = :inline
        )
        @test PT.LogRecord(:info, "x"; width = PT.Fixed(9)).layout.width == PT.Fixed(9)
        @test PT.LogRecord(:info, "x", ["layout" => 1, "time" => 2]).pairs[2].first ==
            "time"
        @test_throws ArgumentError PT.LogFormat(; arrangement = :table)
    end

    @testset "ProgressLine" begin
        test_reference(
            "progress__bar",
            PT.ProgressLine(;
                description = "Propagating", count = 58, total = 100, elapsed = 12
            ),
        )
        test_reference(
            "progress__bar_ascii",
            PT.ProgressLine(;
                description = "Propagating", count = 58, total = 100, elapsed = 12
            );
            unicode = false,
        )
        test_reference(
            "progress__unknown_total",
            PT.ProgressLine(; description = "Loading", count = 7, elapsed = 0.35),
        )
        test_reference(
            "progress__done",
            PT.ProgressLine(;
                description = "Done", count = 5, total = 5, elapsed = 3725, done = true
            ),
        )
        test_reference(
            "progress__columns",
            PT.ProgressLine(;
                description = "Custom",
                count = 2.5,
                total = 10.0,
                elapsed = 61,
                columns = [:description, :count, :bar, :eta],
            ),
        )
        test_reference(
            "progress__narrow",
            PT.ProgressLine(;
                description = "A long description here", count = 1, total = 3, elapsed = 5
            );
            display_size = (24, 30),
        )
        test_reference(
            "progress__fixed", PT.ProgressLine(; count = 0, total = 3, width = PT.Fixed(30))
        )

        @test_throws ArgumentError PT.ProgressFormat(; columns = [:bar, :speed])
        @test_throws ArgumentError PT.ProgressFormat(; spinner_frames = String[])
    end

    @testset "Styled Output" begin
        test_reference(
            "styled__log",
            PT.LogRecord(:warn, "Eclipse entry", ["t" => 1432.0]; time = 1432.0);
            color = true,
        )
        test_reference(
            "styled__progress",
            PT.ProgressLine(; description = "Run", count = 1, total = 2, elapsed = 1);
            color = true,
            display_size = (24, 40),
        )
        test_reference(
            "styled__panel",
            PT.Panel(styled"{red:Hello} {bold:world}"; title = "Colors");
            color = true,
        )
        test_reference(
            "styled__key_value",
            PT.KeyValue(["a" => 1, "b" => PT.Badge("OK")]);
            color = true,
        )
        test_reference("styled__table", PT.Table([1 2; 3 4]); color = true)
        test_reference(
            "styled__markdown",
            PT.MarkdownText("# Title\n\nSome *emph* **strong** `code`");
            color = true,
            display_size = (24, 40),
        )
        test_reference(
            "styled__markdown_headings",
            PT.MarkdownText("# One\n\n## Two\n\n### Three\n\n#### Four");
            color = true,
        )
        test_reference(
            "styled__code", PT.Code("f(x) = 2x # c"; language = :julia); color = true
        )
        test_reference(
            "styled__custom_style",
            PT.Panel(
                "x";
                title = "T",
                style = PT.PanelStyle(;
                    border = Face(; foreground = :magenta),
                    title = Face(; foreground = :green),
                ),
            );
            color = true,
        )
    end
end
