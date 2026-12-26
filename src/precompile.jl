## Description #############################################################################
#
# Precompilation workload. It covers the common elements, a live session, and the logger,
# so that the first output of a session is fast.
#
############################################################################################

@setup_workload begin
    # Text long enough to exercise the wrapping.
    text = "The quick brown fox jumps over the lazy dog. "^3

    document = """
    # Title

    Some *emphasized* and **strong** text with `code`, ``x^2``, and a [link](https://a.b).

    - item
      - nested

    1. first

    > quote

    ```julia
    f(x) = 2x
    ```

    ```
    text
    ```

    | a | b |
    |:--|--:|
    | 1 | 2 |

    ---

    !!! note
        Text.
    """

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

            # Code, and a document with every block of Markdown.
            pretty_terminal(
                io,
                Code("f(x) = 2x"; language = "julia", line_numbers = true);
                color,
                options...,
            )
            pretty_terminal(io, MarkdownText(document); color, options...)

            # Records with the values that need more than one line, in every arrangement.
            for arrangement in (:tree, :inline, :columns)
                record = LogRecord(
                    :info,
                    text,
                    ["k" => 1, "text" => "a\nb", "panel" => Panel("x")];
                    time = 1.5,
                    arrangement,
                )
                pretty_terminal(io, Panel(LogView([record])); color, options...)
            end

            # Detection of the capabilities that are not given.
            pretty_terminal(io, Panel("x"))
            pretty_terminal(io, Panel("x"); color)
            pretty_terminal(String, Panel("x"); color, display_size = (24, 80))

            live(; io, interactive = true) do region
                set_view!(() -> VStack(Any[ProgressBar(; io)]...), region)

                with_logger(PrettyLogger(io)) do
                    @info "Step" k = 1
                end
            end

            for _ in progress(1:2; io, description = "Work")
            end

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

        # Usual keywords of the constructors. Julia compiles each new combination of them.
        for width in (Fill(1), Fixed(20))
            TextBlock(text; width)
            Rule("a"; width)
            Panel(text; width)
            Panel(text; title = "a", width)
            HStack(text; width)
            HStack(text; gap = 1, width)
            VStack(text; width)
            VStack(text; gap = 1, width)
        end

        Panel(text)
        Panel(text; title = "a")
        Panel(text; border = :double)
        Panel(text; title = "a", border = :double)
        Panel(text; title = "a", subtitle = "b")
        Panel(text; height = Fill(1))
        HStack(text, text)
        HStack(text, text; gap = 1)
        VStack(text, text)
        VStack(text, text; gap = 1)
        Grid(["a" "b"])
        Grid(["a" "b"]; gap = 1)
        List(["a"]; marker = :number)
        LogRecord(:info, "a")
        ProgressLine(; description = "a", count = 1, total = 2, elapsed = 3)

        # Function called when Julia exits.
        _live__restore_all()
    end
end

# The default output is the terminal, which must not be used here; hence, the methods that
# need it are compiled without running them.
precompile(pretty_terminal, (Any,))
precompile(PrettyLogger, ())
precompile(ProgressBar, ())
precompile(display, (Any,))
