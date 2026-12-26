## Description #############################################################################
#
# Tests of the entry point and of the `Base.show` methods.
#
############################################################################################

@testset "Printing" verbose = true begin
    panel = PT.Panel("Hello")
    expected = "╭───────╮\n│ Hello │\n╰───────╯"

    @testset "pretty_terminal" begin
        @test pretty_terminal(String, panel; color = false, unicode = true) ==
            expected * "\n"

        io = IOBuffer()
        @test isnothing(pretty_terminal(io, panel; color = false, unicode = true))
        @test String(take!(io)) == expected * "\n"

        # Strings are converted to text.
        @test pretty_terminal(String, "plain text") == "plain text\n"

        # The display size is taken from the IO when it is not given.
        io = IOContext(IOBuffer(), :displaysize => (24, 10))
        pretty_terminal(io, PT.Rule(); unicode = true)
        @test String(take!(io.io)) == "─"^10 * "\n"

        # Colors follow the IO unless the keyword is given.
        io = IOContext(IOBuffer(), :color => true)
        pretty_terminal(io, panel)
        @test occursin('\e', String(take!(io.io)))

        pretty_terminal(io, panel; color = false)
        @test !occursin('\e', String(take!(io.io)))

        @test occursin('\e', pretty_terminal(String, panel; color = true))

        # Trailing spaces are not written.
        output = render_string(
            PT.HStack("left", PT.Spacer(; width = PT.Fill()); width = PT.Fill(1))
        )
        @test output == "left\n"
    end

    @testset "show and print" begin
        io = IOContext(IOBuffer(), :displaysize => (24, 60))

        # `display` renders the element.
        withenv("LANG" => "en_US.UTF-8", "LC_ALL" => nothing, "LC_CTYPE" => nothing) do
            show(io, MIME"text/plain"(), panel)
            @test String(take!(io.io)) == expected

            # `print` renders the element, so string interpolation works.
            print(io, panel)
            @test String(take!(io.io)) == expected
            @test string(PT.Badge("x"; format = PT.badge_format__brackets)) == "[x]"
        end

        # Two-argument `show` gives a compact summary.
        @test sprint(show, panel) == "Panel(TextBlock(\"Hello\"))"
        @test sprint(show, PT.Rule()) == "Rule()"
        @test sprint(show, PT.Rule("Title")) == "Rule(\"Title\")"
        @test sprint(show, PT.HStack("a", "b")) == "HStack(2 items)"
        @test sprint(show, PT.TextBlock("a"^50)) == "TextBlock(\"" * "a"^31 * "…\")"
        @test sprint(show, PT.TextBlock("two\nlines")) == "TextBlock(\"two…\")"
        @test sprint(show, [panel]) == "PrettyTerminals.Panel[Panel(TextBlock(\"Hello\"))]"
        @test sprint(show, PT.TreeNode("a", ["b"])) == "TreeNode(TextBlock(\"a\"), 1 child)"
        @test !occursin('\n', sprint(show, PT.MarkdownText(SAMPLE_MARKDOWN)))
    end

    @testset "Configuration Types" begin
        @test sprint(show, PT.Fixed(30)) == "Fixed(30)"
        @test sprint(show, PT.Fit()) == "Fit()"
        @test sprint(show, PT.Fill(2)) == "Fill(2)"
        @test sprint(show, PT.Fraction(1 // 3)) == "Fraction(1//3)"
        @test sprint(show, PT.Insets()) == "Insets()"
        @test sprint(show, PT.Insets(; left = 2, top = 1)) == "Insets(; top = 1, left = 2)"
        @test sprint(show, PT.Layout()) == "Layout()"
        @test sprint(
            show, PT.Layout(; width = PT.Fill(), padding = (; left = 1), alignment = :c)
        ) == "Layout(; width = Fill(1), padding = Insets(; left = 1), alignment = :c)"
        @test sprint(show, PT.PanelFormat()) == "PanelFormat()"
        @test sprint(show, PT.PanelFormat(; border = :double, title_alignment = :c)) ==
            "PanelFormat(; border = :double, title_alignment = :c)"
        @test sprint(show, PT.ListFormat(; marker = "->")) ==
            "ListFormat(; marker = \"->\")"
        @test startswith(
            sprint(show, PT.PanelStyle(; title = Face(; weight = :bold))),
            "PanelStyle(; title = ",
        )
        @test sprint(show, PT.Measurement(1, 5)) == "Measurement(1, 5)"
        @test sprint(show, PT.RenderedBlock(["ab", "c"])) == "RenderedBlock(2 × 2)"
        @test sprint(show, context()) ==
            "RenderContext((24, 60), color = false, unicode = true, interactive = false)"
    end

    @testset "Exports" begin
        # Only the entry point is exported; everything else is public.
        exported = filter(n -> Base.isexported(PrettyTerminals, n), names(PrettyTerminals))
        @test Set(exported) == Set([:PrettyTerminals, :pretty_terminal])
        @test Base.ispublic(PrettyTerminals, :Panel)
        @test Base.ispublic(PrettyTerminals, :Layout)
        @test Base.ispublic(PrettyTerminals, :theme__ascii)
    end
end
