## Description #############################################################################
#
# Tests of the themes and of the capability detection.
#
############################################################################################

@testset "Themes" verbose = true begin
    @testset "Construction" begin
        theme = PT.Theme(; panel_format = PT.PanelFormat(; border = :double))
        @test sprint(show, theme) == "Theme(panel_format)"

        theme = PT.Theme(;
            panel_format = PT.PanelFormat(; border = :ascii), rule_style = PT.RuleStyle()
        )
        @test sprint(show, theme) == "Theme(panel_format, rule_style)"

        # Objects are passed only by keyword.
        @test_throws MethodError PT.Theme(PT.PanelFormat(; border = :ascii))

        @test_throws ArgumentError PT.Theme(; panel_style = PT.PanelFormat())
        @test PT._theme__key(PT.HStackFormat) === :hstack_format
        @test PT._theme__key(PT.TextBlockStyle) === :text_block_style
        @test PT._theme__key(PT.KeyValueFormat) === :key_value_format
    end

    @testset "Resolution Order" begin
        el = PT.Panel("x"; title_alignment = :r)

        # Package default.
        fmt = PT.themed_format(el, context())
        @test fmt.border === :rounded
        @test fmt.title_alignment === :r
        @test fmt.inner_padding == PT.Insets(; left = 1, right = 1)

        # The theme in effect fills only what the element does not set.
        format = PT.PanelFormat(; border = :double, title_alignment = :c)
        theme  = PT.Theme(; panel_format = format)
        fmt    = PT.themed_format(el, context(; theme))
        @test fmt.border === :double
        @test fmt.title_alignment === :r

        # The global default theme comes after the theme in effect.
        try
            PT.set_default_theme!(
                PT.Theme(;
                    panel_format = PT.PanelFormat(;
                        border = :thick, subtitle_alignment = :c
                    ),
                ),
            )
            @test PT.themed_format(el, context()).border === :thick
            fmt = PT.themed_format(el, context(; theme))
            @test fmt.border === :double
            @test fmt.subtitle_alignment === :c
        finally
            PT.set_default_theme!(PT.Theme())
        end

        @test PT.themed_format(el, context()).border === :rounded
        @test isnothing(PT.themed_format(PT.TextBlock("x"), context()))
    end

    @testset "Scoped Theme" begin
        theme = PT.Theme(; panel_format = PT.PanelFormat(; border = :double))

        inside = PT.with_theme(theme) do
            render_string(PT.Panel("x"))
        end

        @test startswith(inside, "╔")
        @test startswith(render_string(PT.Panel("x")), "╭")

        # The keyword has priority over the scope.
        other = PT.Theme(; panel_format = PT.PanelFormat(; border = :thick))

        inside = PT.with_theme(theme) do
            render_string(PT.Panel("x"); theme = other)
        end

        @test startswith(inside, "┏")

        # The scope is task-local.
        task = PT.with_theme(theme) do
            Threads.@spawn render_string(PT.Panel("x"))
        end

        @test startswith(fetch(task), "╔")
    end

    @testset "ASCII Fallback" begin
        ctx = context(; unicode = false)

        @test PT.themed_format(PT.Panel("x"), ctx).border === :ascii
        @test PT.themed_format(PT.Panel("x"; border = :double), ctx).border === :ascii

        # A shape that is not drawn needs no replacement, and other fields are kept.
        fmt = PT.themed_format(PT.Panel("x"; border = :none, title_alignment = :c), ctx)
        @test fmt.border === :none
        @test fmt.title_alignment === :c

        @test PT.themed_format(PT.HStack("a"), ctx).divider === :none
        @test PT.themed_format(PT.HStack("a"; divider = :single), ctx).divider === :ascii

        # The ASCII theme works even when the terminal supports Unicode.
        @test startswith(render_string(PT.Panel("x"); theme = PT.theme__ascii), "+")
    end

    @testset "Third-Party Types" begin
        # A format type without registration resolves to itself.
        @test PT._theme__resolve(SampleFormat(nothing), PT.Theme(), true) ==
            SampleFormat(nothing)

        theme = PT.Theme(; sample_format = SampleFormat(3))
        @test PT._theme__resolve(SampleFormat(nothing), theme, true) == SampleFormat(3)
        @test PT._theme__resolve(SampleFormat(1), theme, true) == SampleFormat(1)
    end

    @testset "Deriving a Theme" begin
        base = PT.Theme(;
            panel_format = PT.PanelFormat(; border = :double, title_alignment = :c),
            rule_format  = PT.RuleFormat(; line = :double),
        )

        theme = PT.Theme(base; panel_format = PT.PanelFormat(; border = :thick))

        # The fields that are set replace those of the base, and the others are kept.
        @test render_string(PT.Panel("x"; title = "T"); theme) == """
            ┏━ T ━┓
            ┃ x   ┃
            ┗━━━━━┛
            """
        @test render_string(PT.Rule(; width = PT.Fixed(4)); theme) == "════\n"

        # The base is not changed.
        @test render_string(PT.Panel("x"; title = "T"); theme = base) == """
            ╔═ T ═╗
            ║ x   ║
            ╚═════╝
            """

        # Named tuples are merged keyword by keyword.
        base = PT.Theme(;
            markdown_text_format = PT.MarkdownTextFormat(;
                code = (; line_numbers = true), code_language = :none
            ),
        )

        format = PT.MarkdownTextFormat(; code = (; language = "text"))
        theme  = PT.Theme(base; markdown_text_format = format)
        entry  = theme._entries[PT.MarkdownTextFormat]

        @test entry.code == (; line_numbers = true, language = "text")
        @test entry.code_language == :none

        @test_throws ArgumentError PT.Theme(base; panel_format = PT.RuleFormat())
    end

    @testset "Nano Theme" begin
        document = PT.MarkdownText("""
            # Title

            ## Section

            Text with `code`.

            ```julia
            x = 1
            ```

            - item

            > quote

            | a | b |
            |---|---|
            | 1 | 2 |
            """)

        theme = PT.theme__nano()

        # The bands have one column of space to their left and to their right.
        @test split(render_string(document; theme, display_size = (24, 20)), '\n') == [
            " "^14,
            "    Title" * " "^5,
            " "^14,
            "",
            " ▌ Section" * " "^4,
            "",
            "Text with code.",
            "",
            " "^14,
            "   x = 1" * " "^6,
            " "^14,
            "",
            "• item",
            "",
            "▎ quote",
            "",
            " a  b",
            "──────",
            " 1  2",
            "",
        ]

        # Without Unicode, only ASCII characters are used.
        output = render_string(document; theme, unicode = false, display_size = (24, 20))

        @test isascii(output)
        @test occursin(" | Section", output)
        @test occursin("------", output)

        # The bands have the colors of the theme.
        output = render_string(
            PT.MarkdownText("# T"); theme, color = :truecolor, display_size = (24, 10)
        )

        @test output ==
            " \e[48;2;122;157;184m    \e[49m\n" *
              " \e[48;2;122;157;184m   \e[38;2;38;38;36m\e[1mT\e[39m\e[49m\e[22m\n" *
              " \e[48;2;122;157;184m    \e[49m\n"

        # Every variant has a dark and a light palette, and the dark one is the default.
        @test :wood in PT.nano_variants()
        @test length(PT.nano_variants()) == 15

        for variant in PT.nano_variants(), mode in (:dark, :light)
            @test PT.theme__nano(variant; mode) isa PT.Theme
        end

        wood = render_string(
            PT.Rule();
            theme = PT.theme__nano(:wood),
            color = :truecolor,
            display_size = (24, 4),
        )

        @test wood == "\e[38;2;156;126;88m────\e[39m\n"

        light = render_string(
            PT.Rule();
            theme = PT.theme__nano(:wood; mode = :light),
            color = :truecolor,
            display_size = (24, 4),
        )

        @test light == "\e[38;2;128;102;67m────\e[39m\n"

        # The theme styles the elements other than the documents.
        output = render_string(
            PT.Badge("OK"); theme = PT.theme__nano(:wood), color = :truecolor
        )

        @test occursin("\e[48;2;200;144;80m", output)

        @test_throws ArgumentError PT.theme__nano(:unknown)
        @test_throws ArgumentError PT.theme__nano(:wood; mode = :dim)
    end
end
