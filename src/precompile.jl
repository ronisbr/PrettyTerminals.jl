## Description #############################################################################
#
# Precompilation workload. It covers the common elements, a live session, and the logger,
# so that the first output of a session is fast.
#
############################################################################################

@setup_workload begin
    # Text long enough to exercise the wrapping.
    text = "The quick brown fox jumps over the lazy dog. "^3

    # The outputs go to buffers; hence, nothing reaches the terminal during precompilation.
    options = (; display_size = (24, 80), unicode = true)

    @compile_workload begin
        for color in (false, true)
            io = IOBuffer()

            # Text, panel, rule, spacer, and the stacks.
            pretty_terminal(
                io,
                VStack(
                    Rule("Title"),
                    Heading("Title"; bar = "█", underline = :single),
                    Image([0xff0000 0x00ff00; 0x0000ff 0xffffff]; alt = "Colors"),
                    Math("\\frac{a}{b} + x_1^2"),
                    HStack(
                        Panel(text; title = "Left", width = Fill(1)),
                        Panel("Right"; subtitle = "Sub", height = Fill(1));
                        gap = 1,
                    ),
                    Spacer(; height = Fixed(1)),
                    TextBlock(text; alignment = :c);
                    width = Fill(1),
                );
                color,
                options...,
            )

            # Grid and the data elements.
            pretty_terminal(
                io,
                Grid(
                    [
                        Tree(TreeNode("root", [TreeNode("a", ["b"]), "c"])) List([
                            "one", ["two"]
                        ])
                        KeyValue(["key" => 1.0, "other" => "text"]) Badge("OK")
                    ];
                    gap = (; rows = 1, columns = 2),
                );
                color,
                options...,
            )

            # Table, through PrettyTables.jl.
            pretty_terminal(
                io, Table([1 2.0; 3 4.0]; column_labels = ["a", "b"]); color, options...
            )

            # Charts.
            pretty_terminal(
                io,
                VStack(
                    Bar(["a" => 1.0, "b" => 2.5]),
                    Gauge(0.5; label = "Load"),
                    Sparkline([1, 3, 2]),
                );
                color,
                options...,
            )

            # Code and Markdown.
            pretty_terminal(
                io,
                Code("f(x) = 2x"; language = "julia", line_numbers = true);
                color,
                options...,
            )
            pretty_terminal(
                io,
                MarkdownText("# Title\n\nSome *text* with `code`.\n\n- item\n\n> quote");
                color,
                options...,
            )

            # ASCII fallback and the standard display.
            pretty_terminal(io, Panel("x"; title = "t"); color, unicode = false)
            show(io, MIME"text/plain"(), Panel("x"))
            show(io, Panel("x"))

            # Live session with a view, a progress bar, and the logger printing above.
            bar = ProgressBar(; total = 3, description = "Work", io)

            live(; io, interactive = true, color, min_interval = 0, options...) do region
                set_view!(() -> VStack(Rule("Live"), bar), region)

                with_logger(PrettyLogger(io; color, options...)) do
                    for k in progress(1:3; bar)
                        @info "Step" k
                    end

                    @warn "Done" _time = 1.5
                end

                update!(region, Panel("End"))
            end

            # Progress shown by itself and a spinner.
            for _ in progress(1:2; io, transient = true)
            end

            finish!(start!(Spinner(; description = "Wait", io, transient = true)))
        end
    end
end
