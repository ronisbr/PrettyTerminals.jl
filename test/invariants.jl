## Description #############################################################################
#
# Invariants that must hold for every element at every width.
#
############################################################################################

"""
    sample_elements() -> Vector{Pair{String, PT.AbstractElement}}

Return one or more representative instances of every element, each with a name.
"""
function sample_elements()
    panel = PT.Panel(LOREM; title = "Title", subtitle = "Sub")

    return Pair{String, PT.AbstractElement}[
        "TextBlock" => PT.TextBlock(LOREM),
        "TextBlock (crop)" => PT.TextBlock(LOREM; overflow = :crop),
        "TextBlock (wide)" => PT.TextBlock("日本語のテキスト wide ｗｉｄｅ"),
        "TextBlock (box)" => PT.TextBlock(
            "x";
            padding = (; left = 2, right = 1, top = 1),
            margin = (; left = 1, bottom = 1),
        ),
        "Panel" => panel,
        "Panel (fixed)" => PT.Panel("x"; width = PT.Fixed(30), height = PT.Fixed(4)),
        "Panel (borderless)" => PT.Panel("content"; border = :none),
        "Rule" => PT.Rule("Title"),
        "Heading" => PT.Heading("A heading"; bar = "█", underline = :double),
        "Heading (rule)" => PT.Heading("A heading"; rule = :single),
        "Heading (band)" => PT.Heading(
            "A heading";
            width = PT.Fill(),
            inner_padding = (; left = 2, top = 1, bottom = 1),
            style = PT.HeadingStyle(; background = Face(; background = :blue)),
        ),
        "Image" => PT.Image(fill(0x336699, 4, 12); alt = "An image"),
        "Image (border)" => PT.Image(
            fill(0x336699, 4, 12);
            alt = "An image",
            caption = "A caption",
            border = :rounded,
            width = PT.Fill(),
            fit = :natural,
            alignment = :c,
        ),
        "Math" => PT.Math(raw"\sum_{i=1}^{n} x_i = \frac{a + b}{2}"),
        "Spacer" => PT.Spacer(; height = PT.Fixed(2)),
        "Spacer (empty)" => PT.Spacer(),
        "HStack" => PT.HStack(
            panel, PT.Panel("b"; width = PT.Fill(1)), "text"; gap = 1, divider = :single
        ),
        "HStack (fixed)" => PT.HStack(
            PT.Panel("x"; width = PT.Fixed(40)), PT.Panel("y"; width = PT.Fixed(40))
        ),
        "VStack" => PT.VStack(PT.Rule("r"), panel, "text"; gap = 1, divider = :double),
        "Grid" => PT.Grid(["a" panel; PT.Panel("c") "d"]; gap = (; rows = 1, columns = 2)),
        "Tree" => PT.Tree(SAMPLE_TREE),
        "List" => PT.List(["a", LOREM, ["b", "c"]]; marker = :number),
        "KeyValue" => PT.KeyValue(["key" => LOREM, "other" => 1.5]),
        "Badge" => PT.Badge("BADGE"),
        "Table" => PT.Table(reshape(collect(1:36), 3, 12) .* 1001),
        "Bar" => PT.Bar(["a" => 1, "bb" => 2.5]),
        "Gauge" => PT.Gauge(0.4; label = "Load"),
        "Sparkline" => PT.Sparkline(collect(1:80)),
        "Code" => PT.Code(
            "function f(x)\n    return x + 1\nend"; language = "julia", line_numbers = true
        ),
        "MarkdownText" => PT.MarkdownText(SAMPLE_MARKDOWN),
        "LogRecord" => PT.LogRecord(
            :info, LOREM, ["key" => LOREM, "el" => PT.Panel("x")]; time = 12.5
        ),
        "LogRecord (inline)" => PT.LogRecord(
            :warn, LOREM, (; a = 1); time = 12.5, format = PT.log_format__inline
        ),
        "LogRecord (columns)" => PT.LogRecord(
            :error, "msg"; source = "Main f.jl:1", format = PT.log_format__columns
        ),
        "LogView" => PT.LogView([
            PT.LogRecord(:info, "Step $k", (; k); time = k) for k in 1:9
        ]),
        "ProgressLine" => PT.ProgressLine(;
            description = "Working", count = 3, total = 8, elapsed = 75
        ),
        "ProgressLine (spinner)" => PT.ProgressLine(; description = "Waiting", elapsed = 2),
    ]
end

@testset "Invariants" verbose = true begin
    widths = (1, 2, 3, 5, 8, 13, 21, 34, 60, 120)

    @testset "$name" for (name, el) in sample_elements()
        for unicode in (true, false), width in widths
            ctx   = context(; display_size = (24, width), unicode)
            block = PT.render(el, ctx, width)

            # The block is a rectangle that fits in the available width.
            @test block.width <= width
            @test all(l -> textwidth(l) == block.width, block.lines)

            # Rendering is deterministic.
            @test PT.render(el, ctx, width).lines == block.lines

            # The measurement is consistent.
            m = PT.measure(el, ctx)
            @test 0 <= m.minimum <= m.maximum

            # Without Unicode support, the shapes use only ASCII characters. The samples
            # with non-ASCII content are skipped.
            if !unicode && name != "TextBlock (wide)"
                @test all(l -> isascii(String(l)), block.lines)
            end
        end
    end

    @testset "Exact Output at Several Widths" begin
        # Every sample is compared with a stored output at a narrow, a medium, and a wide
        # display, besides the 60 columns used by the element tests.
        for (name, el) in sample_elements(), width in (20, 40, 100)
            slug = replace(lowercase(name), r"[^a-z0-9]+" => "_")
            slug = strip(slug, '_')
            test_reference("width$(width)__$slug", el; display_size = (24, width))
        end
    end

    @testset "No Escape Sequences Without Color" begin
        for (_, el) in sample_elements()
            @test !occursin('\e', render_string(el))
            @test !occursin('\e', render_string(PT.Panel(styled"{red:styled} text")))
        end
    end

    @testset "Nesting Does Not Multiply the Work" begin
        # The number of times that an element is rendered must not double at each level.
        nest(f, el, depth) = foldl((x, _) -> f(x), 1:depth; init = el)
        fill_panel(x) = PT.Panel(x; height = PT.Fill())

        for (limit, f) in (
            (1, x -> PT.Panel(x)),
            (1, x -> PT.VStack(x, "a")),
            (2, x -> PT.HStack(fill_panel(x), "a\nb\nc\nd")),
            (2, x -> PT.Grid([fill_panel(x) "a\nb\nc\nd"])),
            (13, x -> PT.LogRecord(:info, "m", ["k" => x])),
        )
            probe = Probe()
            render_string(nest(f, probe, 12); display_size = (24, 200))
            @test 1 <= probe.content[] <= limit
        end
    end

    @testset "Fit Elements Use Their Measurement" begin
        ctx = context(; display_size = (24, 200))

        for (name, el) in sample_elements()
            el.layout.width isa Union{Nothing, PT.Fit} || continue
            PT.default_width(el) isa PT.Fit || continue
            @test PT.render(el, ctx, 200).width == PT.measure(el, ctx).maximum
        end
    end
end
