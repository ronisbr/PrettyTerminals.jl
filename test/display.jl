## Description #############################################################################
#
# Tests of the display that shows figures in the terminal.
#
############################################################################################

"""
    struct SamplePlot

Value that can be shown as a PNG image, which stands for a figure of a plotting package.
"""
struct SamplePlot
    png::Vector{UInt8}
end

Base.show(io::IO, ::MIME"image/png", plot::SamplePlot) = write(io, plot.png)

"""
    struct BrokenPlot

Figure for which the information of the debugging mode cannot be obtained.
"""
struct BrokenPlot end

PT._figure_details(::BrokenPlot, ::NamedTuple) = error("no details")

@testset "Display of Figures" verbose = true begin
    png  = PT._image__encode_png(fill(0x00336699, 8, 16))
    plot = SamplePlot(png)

    # Number of displays of the package in the display stack.
    installed() = count(d -> d isa PT._FigureDisplay, Base.Multimedia.displays)

    buf = IOBuffer()

    PT._FIGURE_DISPLAY_IO[]       = IOContext(buf, :color => true, :displaysize => (24, 60))
    PT._FIGURE_DISPLAY_GRAPHICS[] = :kitty

    try
        @testset "Installation" begin
            @test installed() == 0

            PT.display_figures!()
            @test installed() == 1

            # Enabling again replaces the display instead of adding another one.
            PT.display_figures!(; width = PT.Fixed(8))
            @test installed() == 1
            current = only(filter(d -> d isa PT._FigureDisplay, Base.Multimedia.displays))

            @test current.options == (; width = PT.Fixed(8))

            PT.display_figures!(false)
            @test installed() == 0

            # The mode is kept with the keywords of the images.
            PT.display_figures!(; mode = :debug, width = PT.Fixed(8))
            current = only(filter(d -> d isa PT._FigureDisplay, Base.Multimedia.displays))

            @test installed() == 1
            @test current.mode == :debug
            @test current.options == (; width = PT.Fixed(8))

            PT.display_figures!()
            current = only(filter(d -> d isa PT._FigureDisplay, Base.Multimedia.displays))

            @test current.mode == :plain

            PT.display_figures!(false)

            @test_throws ArgumentError PT.display_figures!(; mode = :verbose)
            @test installed() == 0

            # The keywords are those of the images, and they are checked at once.
            @test_throws ArgumentError PT.display_figures!(; size = 3)
            @test installed() == 0
        end

        @testset "Figures" begin
            PT.display_figures!()

            # A value that can be shown as a PNG image is drawn in the terminal with its
            # natural size.
            display(plot)

            output = String(take!(buf))

            @test output == pretty_terminal(
                String,
                PT.Image(png);
                color = true,
                graphics = :kitty,
                display_size = (24, 60),
            )
            @test startswith(output, "\e_Ga=T,U=1,q=2,f=100,")

            # The keywords are applied to every figure.
            PT.display_figures!(; width = PT.Fixed(12), border = :rounded, caption = "Plot")
            display(plot)

            @test String(take!(buf)) == pretty_terminal(
                String,
                PT.Image(png; width = PT.Fixed(12), border = :rounded, caption = "Plot");
                color = true,
                graphics = :kitty,
                display_size = (24, 60),
            )

            # The display accepts PNG images, and nothing else.
            figure_display = only(
                filter(d -> d isa PT._FigureDisplay, Base.Multimedia.displays)
            )

            @test displayable(figure_display, MIME"image/png"())
            @test !displayable(figure_display, MIME"text/plain"())
            @test_throws MethodError display(figure_display, "text")
            @test isempty(take!(buf))
        end

        @testset "Debugging Mode" begin
            PT.display_figures!(; mode = :debug)
            display(plot)

            # The escape sequences and the cells of the image are removed to check the box.
            output = replace(String(take!(buf)), r"\e_G[^\e]*\e\\\\" => "")
            output = replace(output, r"\e\[[0-9;:]*m" => "")
            lines  = split(chomp(output), '\n')

            @test startswith(lines[1], "╭─ SamplePlot ─")
            @test endswith(lines[1], "─╮")
            @test occursin('\U10EEEE', lines[2])
            @test lines[end - 4] == "├" * "─"^(textwidth(lines[1]) - 2) * "┤"
            @test startswith(lines[end - 3], "│ Type:   SamplePlot")
            @test startswith(lines[end - 2], "│ Image:  16 × 8 px, $(length(png)) B")
            @test occursin(r"^│ Render: \d+ ms +│$", lines[end - 1])
            @test lines[end] == "╰" * "─"^(textwidth(lines[1]) - 2) * "╯"

            PT.display_figures!()
        end

        @testset "Box of a Figure" begin
            info = (; pixels = (8, 16), bytes = 2048, seconds = 1.2345, unicode = true)

            function box(x, info)
                details = PT._figure_box__details(x, info)
                image   = PT.Image(png; alt = "Plot")

                return PT._FigureBox(image, PT.Layout(), nothing, nothing, "Plot", details)
            end

            @test render_string(box(plot, info); display_size = (24, 60)) == """
                ╭─ Plot ─────────────────────╮
                │       [image: Plot]        │
                ├────────────────────────────┤
                │ Type:   SamplePlot         │
                │ Image:  16 × 8 px, 2.0 KiB │
                │ Render: 1.23 s             │
                ╰────────────────────────────╯
                """

            # Without Unicode, only ASCII characters are used.
            ascii = (; info..., bytes = 100, seconds = 0.0123, unicode = false)

            @test render_string(
                box(plot, ascii); unicode = false, display_size = (24, 60)
            ) == """
                +- Plot -------------------+
                |      [image: Plot]       |
                +--------------------------+
                | Type:   SamplePlot       |
                | Image:  16 x 8 px, 100 B |
                | Render: 12 ms            |
                +--------------------------+
                """

            # The information is wrapped if the terminal is too narrow.
            @test render_string(box(plot, info); display_size = (24, 22)) == """
                ╭─ Plot ─────────────╮
                │   [image: Plot]    │
                ├────────────────────┤
                │ Type:   SamplePlot │
                │ Image:  16 × 8 px, │
                │         2.0 KiB    │
                │ Render: 1.23 s     │
                ╰────────────────────╯
                """

            # The border is that of the panels of the theme.
            theme = PT.Theme(; panel_format = PT.PanelFormat(; border = :double))

            PT.with_theme(theme) do
                lines = split(render_string(box(plot, info); display_size = (24, 60)), '\n')

                @test lines[1] == "╔═ Plot ═════════════════════╗"
                @test lines[3] == "╠════════════════════════════╣"
                @test lines[7] == "╚════════════════════════════╝"
            end

            theme = PT.Theme(; panel_format = PT.PanelFormat(; border = :none))

            PT.with_theme(theme) do
                @test render_string(box(plot, info); display_size = (24, 60)) == """
                           [image: Plot]
                    ────────────────────────────
                     Type:   SamplePlot
                     Image:  16 × 8 px, 2.0 KiB
                     Render: 1.23 s
                    """
            end

            # If the information of a package cannot be obtained, the general one is shown.
            details = PT._figure_box__details(BrokenPlot(), info)

            @test render_string(details) == """
                Type:   BrokenPlot
                Image:  16 × 8 px, 2.0 KiB
                Render: 1.23 s
                Details unavailable: ErrorException
                """
        end

        @testset "Figures of Makie" begin
            info = (;
                pixels = (1000, 1600), bytes = 3 * 1024^2, seconds = 0.5, unicode = true
            )

            figure = Makie.Figure(; size = (800, 500))
            axis   = Makie.Axis(figure[1, 1]; title = "Orbit", limits = (0, 10, -1, 1))

            Makie.lines!(axis, 1:10, sin.(1:10))
            Makie.scatter!(axis, 1:10, cos.(1:10))

            map = Makie.Axis(figure[1:2, 2]; limits = (0.5, 10.5, 0, 2.5))

            Makie.heatmap!(map, reshape(1.0:100.0, 10, 10))
            Makie.Label(figure[2, 1], "note")
            Makie.update_state_before_display!(figure)

            # The versions and the number of atomic plots depend on the version of Makie.
            function details(x, info; kwargs...)
                output = render_string(PT.VStack(PT._figure_details(x, info)...); kwargs...)
                output = replace(output, r"Makie [0-9.]+" => "Makie X")

                return replace(output, r"\d+ atomic plots?" => "N atomic plots")
            end

            @test details(figure, info) == """
                Backend: none (Makie X)
                Figure:  800 × 500, layout 2 × 2
                Image:   1600 × 1000 px, 3.0 MiB, px_per_unit 2.0
                Render:  500 ms
                Figure
                ├ [1, 1] Axis "Orbit"  x 0…10, y -1…1
                │ ├ lines
                │ └ scatter
                ├ [1:2, 2] Axis  x 0.5…10.5, y 0…2.5
                │ └ heatmap
                └ [2, 1] Label
                N atomic plots
                """

            ascii = (; info..., unicode = false)

            @test details(figure, ascii; unicode = false) == """
                Backend: none (Makie X)
                Figure:  800 x 500, layout 2 x 2
                Image:   1600 x 1000 px, 3.0 MiB, px_per_unit 2.0
                Render:  500 ms
                Figure
                + [1, 1] Axis "Orbit"  x 0..10, y -1..1
                | + lines
                | ` scatter
                + [1:2, 2] Axis  x 0.5..10.5, y 0..2.5
                | ` heatmap
                ` [2, 1] Label
                N atomic plots
                """

            # A scene has no layout.
            scene = Makie.Scene(; size = (300, 200))

            Makie.lines!(scene, [0, 1], [0, 1])
            Makie.Scene(scene)

            @test details(scene, info) == """
                Backend: none (Makie X)
                Scene:   300 × 200
                Image:   1600 × 1000 px, 3.0 MiB, px_per_unit 5.33
                Render:  500 ms
                Scene
                ├ lines
                └ Scene
                N atomic plots
                """
        end

        @testset "Terminals without Graphics" begin
            PT.display_figures!()

            figure_display = only(
                filter(d -> d isa PT._FigureDisplay, Base.Multimedia.displays)
            )

            # Without a protocol of the terminal, the figures are left to the other
            # displays.
            for graphics in (:blocks, :none)
                PT._FIGURE_DISPLAY_GRAPHICS[] = graphics

                @test !displayable(figure_display, MIME"image/png"())
                @test_throws MethodError display(figure_display, plot)
                @test_throws MethodError display(figure_display, MIME"image/png"(), plot)
                @test isempty(take!(buf))
            end

            # An output that is not a terminal has none.
            PT._FIGURE_DISPLAY_GRAPHICS[] = nothing

            @test !displayable(figure_display, MIME"image/png"())
        end
    finally
        PT.display_figures!(false)

        PT._FIGURE_DISPLAY_IO[]       = nothing
        PT._FIGURE_DISPLAY_GRAPHICS[] = nothing
    end

    @test installed() == 0
end
