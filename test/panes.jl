## Description #############################################################################
#
# Tests of the panes of a terminal multiplexer.
#
############################################################################################

import Markdown
import REPL

"""
    mutable struct FakeMultiplexer <: PT._PaneBackend

Multiplexer that records what the package asks for instead of opening panes. The content
of a pane is kept in a regular file.
"""
mutable struct FakeMultiplexer <: PT._PaneBackend
    size::Tuple{Int, Int}
    open::Dict{String, String}
    opened::Vector{Any}
    closed::Vector{String}
    refreshed::Vector{String}
end

FakeMultiplexer() =
    FakeMultiplexer((10, 30), Dict{String, String}(), [], String[], String[])

PT._pane_key(::FakeMultiplexer) = "fake"

function PT._pane_open(backend::FakeMultiplexer, pane::PT.Pane, path::String)
    # A regular file takes the place of the named pipe, which would wait for a reader.
    rm(path; force = true)
    touch(path)

    id = "block-$(length(backend.opened) + 1)"

    push!(backend.opened, (pane.name, only(pane.anchor), pane.ratio, pane.pager))
    backend.open[id] = pane.name

    return id
end

function PT._pane_find(backend::FakeMultiplexer, name::String)
    for (id, label) in backend.open
        label == name && return id
    end

    return nothing
end

PT._pane_size(b::FakeMultiplexer, id::String) = haskey(b.open, id) ? b.size : nothing

PT._pane_refresh(b::FakeMultiplexer, id::String) = (push!(b.refreshed, id); nothing)

function PT._pane_close(backend::FakeMultiplexer, id::String)
    push!(backend.closed, id)
    delete!(backend.open, id)

    return nothing
end

@testset "Panes" verbose = true begin
    backend = FakeMultiplexer()

    # Content of the file of a pane.
    content(pane) = read(PT._pane__path(backend, pane.name, pane._paged), String)

    # Expected output of an element in a pane of the fake multiplexer.
    function expected(el; graphics = :kitty, kwargs...)
        color = PT._pane__color()

        return pretty_terminal(
            String, el; display_size = (10, 30), color, graphics, kwargs...
        )
    end

    try
        @testset "Creation" begin
            pane = PT.Pane("test-a")

            @test pane.anchor == [:current => :auto]
            @test pane.ratio == 40
            @test pane.update == :replace
            @test !pane.pager
            @test sprint(show, pane) == "Pane(\"test-a\", :current => :auto, 40%)"

            # A pane is unique by its name, and the keywords replace its options.
            same = PT.Pane(
                "test-a";
                anchor = :current => :below,
                ratio = 25,
                update = :append,
                pager = true,
            )

            @test same === pane
            @test pane.anchor == [:current => :below]
            @test pane.ratio == 25
            @test sprint(show, pane) ==
                "Pane(\"test-a\", :current => :below, 25%, append, pager)"
            @test PT.Pane("test-a").ratio == 25
            @test PT.Pane("test-b") !== pane

            # The anchor is a position or a label, with its side, and it can be restored.
            anchor(value) = PT.Pane("test-b"; anchor = value).anchor

            @test anchor(:above => :right) == [:above => :right]
            @test anchor(SubString("editor", 1) => :auto) == ["editor" => :auto]
            @test sprint(show, PT.Pane("test-b")) ==
                "Pane(\"test-b\", \"editor\" => :auto, 40%)"

            # Many anchors are in order of preference.
            many = ["docs" => :below, :above => :right]

            @test anchor(many) == many
            @test PT.Pane("test-b").anchor == many
            @test sprint(show, PT.Pane("test-b")) ==
                "Pane(\"test-b\", [\"docs\" => :below, :above => :right], 40%)"
            @test anchor(:current => :tab) == [:current => :tab]
            @test anchor(:current => :auto) == [:current => :auto]

            @test_throws ArgumentError anchor(:above)
            @test_throws ArgumentError anchor("docs")
            @test_throws ArgumentError anchor(["docs", :above])
            @test_throws ArgumentError anchor([])
            @test_throws ArgumentError anchor(:auto => :right)
            @test_throws ArgumentError anchor(:tab => :right)
            @test_throws ArgumentError anchor("" => :right)
            @test_throws ArgumentError anchor(1 => :right)
            @test_throws ArgumentError anchor(:above => "right")
            @test_throws ArgumentError anchor(["docs" => :below, :above => :current])
            @test_throws MethodError PT.Pane("test-b"; side = :right)
            @test PT.Pane("test-b").anchor == [:current => :auto]

            @test_throws ArgumentError PT.Pane("")
            @test_throws ArgumentError PT.Pane("a/b")
            @test_throws ArgumentError PT.Pane("a'b")
            @test_throws ArgumentError PT.Pane("test-a"; anchor = :current => :top)
            @test_throws ArgumentError PT.Pane("test-a"; update = :clear)
            @test_throws ArgumentError PT.Pane("test-a"; ratio = 0)
            @test_throws ArgumentError PT.Pane("test-a"; ratio = 100)
        end

        @testset "Without a Multiplexer" begin
            pane = PT.Pane("test-none")

            @test !isopen(pane)
            @test displaysize(pane) == displaysize(stdout)
            @test close(pane) === nothing

            # The output goes to the current terminal.
            path = tempname()

            open(path, "w") do io
                redirect_stdout(io) do
                    pretty_terminal(pane, PT.Panel("Hello"); color = false, unicode = false)
                end
            end

            @test read(path, String) == "+-------+\n| Hello |\n+-------+\n"
            @test !isopen(pane)
        end

        PT._PANE_BACKEND[] = backend

        # The content is sent to these panes through named pipes, which Windows does not
        # have. The package does not use panes there.
        if !Sys.iswindows()
            @testset "Replacing the Content" begin
                pane = PT.Pane("test-replace"; anchor = :current => :above, ratio = 30)

                @test !isopen(pane)

                pretty_terminal(pane, PT.Panel("One"))

                @test isopen(pane)
                @test backend.opened == [("test-replace", :current => :above, 30, false)]
                @test displaysize(pane) == (10, 30)

                # The pane is cleared, and the last line break is not written.
                @test content(pane) == PT._PANE_CLEAR * chomp(expected(PT.Panel("One")))

                pretty_terminal(pane, PT.Rule("Two"))

                @test content(pane) == PT._PANE_CLEAR * chomp(expected(PT.Rule("Two")))
                @test length(backend.opened) == 1

                # The width is that of the pane, and the keywords replace the defaults.
                @test occursin("─"^24, content(pane))

                pretty_terminal(
                    pane, PT.Rule("Two"); display_size = (10, 12), color = false
                )

                @test content(pane) == PT._PANE_CLEAR * "─ Two ──────"
            end

            @testset "Reusing and Closing" begin
                pane = PT.Pane("test-replace")
                id   = pane._id

                # A pane closed in the multiplexer is opened again.
                PT._pane_close(backend, id)

                @test !isopen(pane)

                pretty_terminal(pane, "again")

                @test isopen(pane)
                @test pane._id != id
                @test length(backend.opened) == 2

                # A pane left open by another session is found by its label.
                id       = pane._id
                pane._id = nothing

                pretty_terminal(pane, "found")

                @test pane._id == id
                @test length(backend.opened) == 2

                close(pane)

                @test !isopen(pane)
                @test last(backend.closed) == id
                @test !ispath(PT._pane__path(backend, pane.name, false))
            end

            @testset "Pager and Appending" begin
                pane = PT.Pane("test-pager"; pager = true)

                pretty_terminal(pane, PT.Panel("One"))

                @test last(backend.opened) == ("test-pager", :current => :auto, 40, true)
                @test backend.refreshed == [pane._id]

                # The pager receives the output alone, with the images as half blocks.
                @test content(pane) == expected(PT.Panel("One"); graphics = :blocks)

                # The pager is told that it quits to load new content.
                reload = PT._pane__path(backend, pane.name, true) * PT._PANE_RELOAD

                @test isfile(reload)

                # While the pager has not loaded the content, it is not asked to quit again.
                pretty_terminal(pane, "Two")

                @test content(pane) == expected("Two"; graphics = :blocks)
                @test length(backend.refreshed) == 1

                # The pager removes the file when it loads the content.
                rm(reload)
                pretty_terminal(pane, "Two")

                @test length(backend.refreshed) == 2

                rm(reload)

                pane.update = :append
                pretty_terminal(pane, "Three")

                @test content(pane) ==
                    expected("Two"; graphics = :blocks) *
                      expected("Three"; graphics = :blocks)

                # Changing the kind of the pane opens it again.
                id         = pane._id
                pane.pager = false

                pretty_terminal(pane, "Four")

                @test id in backend.closed
                @test pane._id != id
                @test last(backend.opened) == ("test-pager", :current => :auto, 40, false)

                # A line left without its break is finished before what is appended.
                pane.update = :replace
                pretty_terminal(pane, "Five")

                @test content(pane) == PT._PANE_CLEAR * chomp(expected("Five"))
                @test pane._unfinished

                pane.update = :append
                pretty_terminal(pane, "Six")

                @test content(pane) == "\n" * expected("Six")
                @test !pane._unfinished

                close(pane)
            end

            @testset "Figures in a Pane" begin
                png  = PT._image__encode_png(fill(0x00336699, 8, 16))
                plot = SamplePlot(png)
                pane = PT.Pane("test-figures")

                PT.display_figures!(; pane = "test-figures")

                current = only(
                    filter(d -> d isa PT._FigureDisplay, Base.Multimedia.displays)
                )

                @test current.pane === pane
                @test displayable(current, MIME"image/png"())

                # A figure fills the pane.
                display(plot)

                image = PT.Image(
                    png; alt = "SamplePlot", width = PT.Fixed(30), height = PT.Fixed(10)
                )

                @test content(pane) == PT._PANE_CLEAR * chomp(expected(image))
                @test occursin("\e_Ga=T,U=1,q=2,f=100,", content(pane))

                # The keywords of the size replace that default.
                PT.display_figures!(; pane, width = PT.Fixed(12))
                display(plot)

                image = PT.Image(png; alt = "SamplePlot", width = PT.Fixed(12))

                @test content(pane) == PT._PANE_CLEAR * chomp(expected(image))

                # In the debugging mode, the box is shown in the pane.
                PT.display_figures!(; pane, mode = :debug)
                display(plot)

                @test occursin("SamplePlot", content(pane))
                @test occursin("Render", content(pane))

                # Without a multiplexer, the figures are left to the current terminal.
                PT._PANE_BACKEND[] = nothing

                @test !PT._figure_display__in_pane(current)

                PT._PANE_BACKEND[] = backend

                PT.display_figures!(false)
                close(pane)
            end
        end

        @testset "Documentation in a Pane" begin
            installed() = count(d -> d isa PT._DocsDisplay, Base.Multimedia.displays)

            @test installed() == 0

            document = Markdown.parse("# Title\n\nSome text.")

            # By default, the documents are shown in the current terminal.
            PT.display_docs!()

            @test installed() == 1

            current = only(filter(d -> d isa PT._DocsDisplay, Base.Multimedia.displays))

            @test isnothing(current.pane)

            path = tempname()

            open(path, "w") do io
                redirect_stdout(() -> display(current, document), io)
            end

            @test read(path, String) == render_string(
                PT.MarkdownText(document);
                theme = PT.theme__nano(),
                display_size = displaysize(stdout),
            )

            PT.display_docs!(; pane = "test-docs")

            @test installed() == 1

            # A pane created for the documentation has a pager.
            pane = PT.Pane("test-docs")

            @test pane.pager

            current = only(filter(d -> d isa PT._DocsDisplay, Base.Multimedia.displays))

            @test current.pane === pane
            @test current.theme isa PT.Theme

            display(document)

            element = PT.MarkdownText(document)
            modern  = expected(element; graphics = :blocks, theme = PT.theme__nano())

            # The documents have the default nano theme by default.
            @test content(pane) == modern
            @test content(pane) != expected(element; graphics = :blocks)
            @test occursin("Title", content(pane))

            # Another theme can be selected.
            PT.display_docs!(; pane = "test-docs", theme = PT.theme__default)
            display(document)

            @test content(pane) == expected(element; graphics = :blocks)

            format = PT.MarkdownTextFormat(; headings = ((; underline = :double),))
            theme  = PT.Theme(PT.theme__nano(); markdown_text_format = format)

            PT.display_docs!(; pane = "test-docs", theme)
            display(document)

            @test content(pane) == expected(element; graphics = :blocks, theme)
            @test content(pane) != modern

            PT.display_docs!(; pane = "test-docs")

            # Documents inside a document, as in the documentation of a function with
            # several methods, are shown as their blocks.
            nested = Markdown.MD(Any[document, Markdown.parse("More text.")])

            @test render_string(PT.MarkdownText(nested)) ==
                render_string(PT.MarkdownText("# Title\n\nSome text.\n\nMore text."))

            # The images of a docstring are resolved against the directory of the file in
            # which it was written, wherever the session is.
            source = mktempdir()
            asset  = joinpath(pkgdir(PT), "docs", "src", "assets", "math_typeset.png")

            cp(asset, joinpath(source, "figure.png"))

            docstring = Markdown.parse("Text.\n\n![A figure](figure.png)")
            docstring.meta[:path] = joinpath(source, "file.jl")

            wrapped = Markdown.MD(Any[docstring])
            drawn(el) = occursin("\e_G", render_string(el; graphics = :kitty, color = true))

            @test drawn(PT.MarkdownText(wrapped))
            @test !drawn(PT.MarkdownText("![A figure](figure.png)"))

            # A selected directory has precedence.
            @test !drawn(PT.MarkdownText(wrapped; image_root = mktempdir()))

            # The messages that the help mode adds are shown as text with their faces.
            format  = (; color = :cyan, bold = true)
            message = REPL.Message("Extended help is available.", format)
            helped  = Markdown.MD(Any[Markdown.parse("Some text."), message])

            @test render_string(PT.MarkdownText(helped)) ==
                "Some text.\n\nExtended help is available.\n"
            @test occursin(
                "\e[36m\e[1mExtended help is available.",
                render_string(PT.MarkdownText(helped); color = true),
            )

            unknown = REPL.Message("Plain message.", nothing)

            @test render_string(PT.MarkdownText(Markdown.MD(Any[unknown]))) ==
                "Plain message.\n"

            # An existing pane is used as it is.
            plain = PT.Pane("test-plain")

            PT.display_docs!(; pane = "test-plain")

            @test !plain.pager

            # Without a multiplexer, the documents of a pane are shown in the current
            # terminal. Only the Markdown documents are handled.
            PT._PANE_BACKEND[] = nothing
            current = only(filter(d -> d isa PT._DocsDisplay, Base.Multimedia.displays))

            open(path, "w") do io
                redirect_stdout(() -> display(current, document), io)
            end

            @test occursin("Title", read(path, String))
            @test_throws MethodError display(current, "text")

            PT._PANE_BACKEND[] = backend

            PT.display_docs!(false)

            @test installed() == 0

            close(pane)
        end

        @testset "Command of the Pager" begin
            # The extension of TerminalPager.jl selects it as the pager.
            pager = PT._PANE_PAGER[]

            @test !isnothing(pager)

            command = PT._pane__pager_command("/tmp/a file.txt")

            @test command.exec[1] == "env"
            @test startswith(command.exec[2], "JULIA_LOAD_PATH=")
            @test startswith(command.exec[3], "JULIA_DEPOT_PATH=")
            @test command.exec[4] == joinpath(Sys.BINDIR, Base.julia_exename())
            @test occursin("TerminalPager.pager", command.exec[end - 2])
            @test occursin("exit()", command.exec[end - 2])
            @test command.exec[end - 1] == "/tmp/a file.txt"
            @test command.exec[end] == "/tmp/a file.txt.reload"

            # The program of the other process is valid.
            @test Meta.parseall(command.exec[end - 2]) isa Expr
            @test !any(
                x -> x isa Expr && x.head in (:error, :incomplete),
                Meta.parseall(command.exec[end - 2]).args,
            )

            # Without it, the pager is `less`, opened again when it quits to load new
            # content. If the user quits it, the command ends.
            PT._PANE_PAGER[] = nothing

            try
                command = PT._pane__pager_command("/tmp/it's.txt")

                @test command.exec[1:2] == ["sh", "-c"]
                file = "'/tmp/it'\\''s.txt"

                @test command.exec[3] ==
                    "while :; do while [ ! -s $file' ]; do sleep 0.1; done; clear; " *
                      "LESS= less -R -c $file' || sleep 1; " *
                      "[ -e $file.reload' ] || exit 0; rm -f $file.reload'; done"
            finally
                PT._PANE_PAGER[] = pager
            end
        end

        # The content is sent through a named pipe, which Windows does not have.
        Sys.iswindows() || @testset "Command without a Pager" begin
            mktempdir() do directory
                path = joinpath(directory, "it's.fifo")

                @test ccall(:mkfifo, Cint, (Cstring, Cuint), path, 0o600) == 0

                command = PT._pane__viewer_command(path)

                @test command.exec[1:2] == ["sh", "-c"]

                # The command runs without a terminal here; hence, `stty` fails.
                keys    = Pipe()
                output  = Pipe()
                streams = pipeline(command; stdin = keys, stdout = output, stderr = devnull)
                process = run(streams; wait = false)

                close(output.in)

                open(io -> write(io, "One"), path, "w")

                @test String(read(output, 3)) == "One"

                # The other keys, including Enter, do not close the pane.
                write(keys, "x\n")
                sleep(0.5)

                @test process_running(process)

                open(io -> write(io, "Two"), path, "w")

                @test String(read(output, 3)) == "Two"

                write(keys, "q")
                wait(process)

                @test success(process)

                # The output ends only if the process that reads the pipe also ended.
                @test isempty(read(output))
            end
        end

        @testset "Output of rex" begin
            created = """{"anchor_id": "block:a", "block_ids": ["block:b"]}"""

            @test PT._rex__created(created) == "block:b"
            @test isnothing(PT._rex__created("{}"))

            size = """{"columns":145,"rows":57,"cell_width_px":17,"desired":[]}"""

            @test PT._rex__size(size) == (57, 145)
            @test isnothing(PT._rex__size("""{"columns":145}"""))

            blocks = """
                [{"block_id": "block:a", "label": "shell", "flavor": "x"},
                 {"block_id": "block:b", "label": "docs", "flavor": "x"}]
                """

            @test PT._rex__labeled(blocks, "docs") == "block:b"
            @test PT._rex__labeled(blocks, "shell") == "block:a"
            @test isnothing(PT._rex__labeled(blocks, "figures"))

            # The best fit divides the longer dimension in pixels.
            wide = """{"columns":295,"rows":57,"cell_width_px":17,"cell_height_px":43}"""
            tall = """{"columns":96,"rows":57,"cell_width_px":17,"cell_height_px":43}"""

            @test PT._rex__best_side(wide) == :right
            @test PT._rex__best_side(tall) == :above
            @test PT._rex__best_side("""{"columns":100,"rows":50}""") == :right
            @test PT._rex__best_side("""{"columns":99,"rows":50}""") == :above
            @test PT._rex__best_side("{}") == :right

            rex = PT._RexBackend("session:01a2-b", "block:a")

            @test PT._pane_key(rex) == "session_01a2-b"
            @test endswith(PT._pane__path(rex, "my docs", true), "my+docs.txt")
            @test endswith(PT._pane__path(rex, "figures", false), "figures.fifo")
        end

        @testset "Anchor in rex" begin
            # Two blocks above the current terminal, a block below it, and a floating one.
            window = """
                {"window_id": "window:a", "layers": [
                 {"layer_id": "layer:a", "kind": "tiled", "bounds": [0, 0, 1, 1],
                  "layout": {"rect": [0, 0, 1, 1], "split": {
                   "before": {"rect": [0, 0, 1, 0.6], "split": {
                    "before": {"rect": [0, 0, 0.3, 0.6], "block_id": "block:tree"},
                    "after": {"rect": [0.3, 0, 0.7, 0.6], "block_id": "block:editor"}}},
                   "after": {"rect": [0, 0.6, 1, 0.4], "split": {
                    "before": {"rect": [0, 0.6, 1, 0.1], "block_id": "block:julia"},
                    "after": {"rect": [0, 0.7, 1, 0.3], "block_id": "block:log"}}}}},
                  "blocks": [{"block_id": "block:tree", "label": "tree"}]},
                 {"layer_id": "layer:b", "kind": "floating", "bounds": [0.1, 0.1, 0.5, 0.5],
                  "layout": {"rect": [0, 0, 1, 0.6], "block_id": "block:float"}}]}
                """

            neighbor(id, position, panes = String[]) =
                PT._rex__neighbor(window, id, position, panes)

            # The longest shared edge is selected.
            @test neighbor("block:julia", :above) == "block:editor"
            @test neighbor("block:julia", :below) == "block:log"
            @test neighbor("block:log", :above) == "block:julia"
            @test neighbor("block:tree", :right) == "block:editor"
            @test neighbor("block:editor", :left) == "block:tree"

            # A pane of the package is selected only if there is nothing else.
            @test neighbor("block:julia", :above, ["block:editor"]) == "block:tree"
            @test neighbor("block:julia", :below, ["block:log"]) == "block:log"

            # The blocks of the other layers are not neighbors.
            @test isnothing(neighbor("block:julia", :left))
            @test isnothing(neighbor("block:tree", :above))
            @test isnothing(neighbor("block:float", :below))
            @test isnothing(neighbor("block:unknown", :above))
            @test isnothing(PT._rex__neighbor("{}", "block:julia", :above, String[]))

            # A program that answers with these blocks and records how the pane is opened
            # stands for rex. The panes are not supported on Windows.
            Sys.iswindows() || mktempdir() do directory
                blocks = """[{"block_id": "block:log", "label": "log"}]"""
                cells  = "\"cell_width_px\": 9, \"cell_height_px\": 21"
                size   = """
                    {"columns": 200, "rows": 40, $cells, "owner": "client:a",
                     "desired":[{}]}
                    """

                # The new block is in another window, of which it takes the lower half.
                other = """
                    {"layers": [{"layer_id": "layer:c", "layout": {"split": {
                     "before": {"rect": [0, 0, 1, 0.5], "block_id": "block:docs"},
                     "after": {"rect": [0, 0.5, 1, 0.5], "block_id": "block:new"}}}}]}
                    """
                windows = """
                    {"active_window_id": "window:a", "windows": [
                     {"window_id": "window:a", "focused_block_id": "block:julia",
                      "layers": [{"blocks": [{"block_id": "block:editor"},
                                             {"block_id": "block:julia"}]}]},
                     {"window_id": "window:b", "focused_block_id": "block:new",
                      "layers": [{"blocks": [{"block_id": "block:new"}]}]}]}
                    """
                tab = """
                    {"layers": [{"layer_id": "layer:c", "layout":
                     {"rect": [0, 0, 1, 1], "block_id": "block:new"}}]}
                    """

                write(joinpath(directory, "window"), window)
                write(joinpath(directory, "blocks"), blocks)
                write(joinpath(directory, "size"), size)
                write(joinpath(directory, "windows"), windows)

                program = joinpath(directory, "rex")

                write(
                    program,
                    """
                    #!/bin/sh
                    cd '$directory'
                    case "\$1 \$2 \$5" in
                        "window inspect "*)
                            [ "\$3" = window:new ] && cat other || cat window ;;
                        "window ls "*) cat windows ;;
                        "-C "*) echo "\$@" > goto ;;
                        "block inspect "*) echo '{"window_id": "window:new"}' ;;
                        "block ls "*) cat blocks ;;
                        "block call resize") echo "\$4 \$6" > resize ;;
                        "block call size") cat size ;;
                        split*|run*)
                            echo "\$@" > split; echo '{"block_ids": ["block:new"]}' ;;
                    esac
                    """,
                )
                chmod(program, 0o700)

                # Return the block that is split and the side.
                function opened(anchor; current = "block:julia")
                    pane = PT.Pane("test-anchor"; anchor)
                    rex  = PT._RexBackend("session:s", current)

                    id = withenv("PATH" => directory * ":" * ENV["PATH"]) do
                        return PT._pane_open(rex, pane, joinpath(directory, "a.fifo"))
                    end

                    @test id == "block:new"

                    command = read(joinpath(directory, "split"), String)
                    block   = match(r" -b (\S+) -- ", command)

                    return (
                        isnothing(block) ? nothing : block[1],
                        match(r"--split=(\S+)", command)[1],
                    )
                end

                @test opened(:current => :auto) == ("block:julia", "right")
                @test opened(:current => :left) == ("block:julia", "left")
                @test opened(:above => :auto) == ("block:editor", "right")
                @test opened(:above => :below) == ("block:editor", "below")
                @test opened("log" => :left) == ("block:log", "left")

                # Without the anchor, the pane is opened as by default.
                @test opened(:left => :below) == ("block:julia", "right")
                @test opened("unknown" => :below) == ("block:julia", "right")

                # The first anchor that exists is used, with its own side.
                @test opened(["log" => :below, :above => :left]) == ("block:log", "below")
                @test opened([:above => :left, "log" => :below]) == ("block:editor", "left")
                @test opened(["unknown" => :below, :above => :left]) ==
                    ("block:editor", "left")
                @test opened(["unknown" => :left, :left => :above, "log" => :below]) ==
                    ("block:log", "below")

                # The current terminal always exists; hence, it ends the search.
                many = ["unknown" => :left, :current => :above, "log" => :left]

                @test opened(many) == ("block:julia", "above")
                @test opened(["unknown" => :below, :left => :below]) ==
                    ("block:julia", "right")

                # Without the block of the current terminal, rex uses the focused one.
                @test opened(:above => :below; current = "") == (nothing, "right")

                # The application gave a size to the block; hence, it is not changed.
                @test !ispath(joinpath(directory, "resize"))

                # Return the command that opens the pane and the size that is set.
                function hidden(anchor, window; current = "block:julia")
                    write(joinpath(directory, "other"), window)
                    rm(joinpath(directory, "resize"); force = true)

                    pane = PT.Pane("test-anchor"; anchor)
                    rex  = PT._RexBackend("session:s", current)

                    withenv("PATH" => directory * ":" * ENV["PATH"]) do
                        return PT._pane_open(rex, pane, joinpath(directory, "a.fifo"))
                    end

                    resize = joinpath(directory, "resize")

                    return (
                        first(split(read(joinpath(directory, "split"), String), " -- ")),
                        ispath(resize) ? readchomp(resize) : nothing,
                    )
                end

                # A new tab does not divide the anchor, and it has the size of the current
                # tab, of which the current terminal takes a tenth of the height here.
                run = "run --focus=true -s session:s --label test-anchor --json"
                px  = "\"cell_width_px\":9,\"cell_height_px\":21"

                @test hidden(:current => :tab, tab) ==
                    (run, "block:new {\"rows\":400,\"columns\":200,$px}")

                # The application is asked to show the new tab, which is the second one.
                goto = joinpath(directory, "goto")

                @test readchomp(goto) ==
                    "-C client:a do client.tab.goto index=2 -s session:s"

                rm(goto)

                @test PT._rex__tab_index(windows, "block:julia") == 1
                @test PT._rex__tab_index(windows, "block:new") == 2
                @test isnothing(PT._rex__tab_index(windows, "block:unknown"))

                @test hidden("log" => :below, tab)[1] != run
                @test !ispath(goto)

                @test hidden(["unknown" => :below, :current => :tab], tab)[1] == run
                @test hidden("log" => :tab, tab)[1] == run

                # Without the block of the current terminal, the size is not known.
                @test hidden(:current => :tab, tab; current = "") == (run, nothing)
                @test hidden(:current => :tab, "{}") == (run, nothing)

                # A block that divides another one in a tab that is not shown.
                write(joinpath(directory, "size"), replace(size, "{}" => ""))

                @test hidden("log" => :below, other)[2] ==
                    "block:new {\"rows\":198,\"columns\":200,$px}"
            end
        end

        @testset "Detection of rex" begin
            # A program that only answers which session has the block stands for rex. The
            # panes are not supported on Windows.
            Sys.iswindows() || mktempdir() do directory
                program = joinpath(directory, "rex")
                answer  = """{"session_id": "session:s", "block": {"block_id": "block:a"}}"""
                write(program, "#!/bin/sh\n[ \"\$3\" = block:a ] && echo '$answer'\n")
                chmod(program, 0o700)

                detect(; block = nothing, session = nothing) = withenv(
                    "PATH" => directory * ":" * ENV["PATH"],
                    "REX_BLOCK" => block,
                    "REX_SESSION" => session,
                ) do
                    PT._PANE_BACKEND[] = :detect
                    return PT._pane__backend()
                end

                # The session is found from the block, and it is asked only once.
                @test detect(; block = "block:a") == PT._RexBackend("session:s", "block:a")
                @test PT._PANE_BACKEND[] == PT._RexBackend("session:s", "block:a")

                # The older versions of rex set the session.
                @test detect(; block = "block:b", session = "session:t") ==
                    PT._RexBackend("session:t", "block:b")

                # Outside rex, or with a block that no longer exists, there is no pane.
                @test isnothing(detect())
                @test isnothing(detect(; block = "block:b"))
            end

            PT._PANE_BACKEND[] = nothing
        end
    finally
        PT.display_figures!(false)
        PT.display_docs!(false)

        PT._PANE_BACKEND[] = nothing
    end
end
