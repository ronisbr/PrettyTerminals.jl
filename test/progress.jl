## Description #############################################################################
#
# Tests of the progress states.
#
############################################################################################

@testset "Progress" verbose = true begin
    @testset "State" begin
        io  = IOBuffer()
        bar = PT.ProgressBar(; total = 10, description = "Work", io, transient = true)

        # Creating a bar draws nothing and starts nothing.
        @test isempty(take!(io))
        @test isempty(PT._LIVE_REGIONS)
        @test sprint(show, bar) == "ProgressBar(\"Work\", 0/10)"

        snapshot = PT.element(bar)
        @test snapshot isa PT.ProgressLine
        @test snapshot.content.count == 0
        @test snapshot.content.total == 10
        @test snapshot.content.elapsed == 0
        @test !snapshot.content.done

        PT.next!(bar)
        PT.next!(bar, 2; description = "More")
        @test sprint(show, bar) == "ProgressBar(\"More\", 3/10)"

        PT.update!(bar, 7)
        @test PT.element(bar).content.count == 7

        PT.finish!(bar)
        @test PT.element(bar).content.done

        # The clock stops when the bar finishes.
        elapsed = PT.element(bar).content.elapsed
        sleep(0.02)
        @test PT.element(bar).content.elapsed == elapsed

        # A transient bar leaves nothing behind.
        PT.finish!(bar)
        @test isempty(take!(io))
        @test isempty(PT._LIVE_REGIONS)

        @test_throws ArgumentError PT.ProgressBar(; total = -1)
    end

    @testset "Time Format" begin
        @test PT._progress__format_time(0) == "00:00"
        @test PT._progress__format_time(59.4) == "00:59"
        @test PT._progress__format_time(61) == "01:01"
        @test PT._progress__format_time(3725) == "1:02:05"
        @test PT._progress__format_time(Inf) == "00:00"
        @test PT._progress__format_time(-5) == "00:00"
    end

    @testset "Shown by Itself" begin
        io = IOBuffer()

        # On a stream that is not interactive, only the final line is printed.
        visited = Int[]

        for k in PT.progress(1:3; description = "Auto", io)
            push!(visited, k)
            @test length(PT._LIVE_REGIONS) == 1
        end

        output = String(take!(io))

        @test visited == [1, 2, 3]
        @test !occursin('\e', output)
        @test count('\n', output) == 1
        @test occursin("Auto", output)
        @test occursin("100%", output)
        @test isempty(PT._LIVE_REGIONS)

        # A loop that ends early leaves the region open, which `stop!` closes.
        for _ in PT.progress(1:3; description = "Early", io)
            break
        end

        @test length(PT._LIVE_REGIONS) == 1
        PT.stop!(io)
        @test isempty(PT._LIVE_REGIONS)
        @test isempty(take!(io))

        # A bar that is still running when its region is closed goes on without being shown,
        # and it does not write to a region that is opened later.
        bar = PT.start!(PT.ProgressBar(; total = 2, description = "Lost", io))
        PT.stop!(io)
        PT.next!(bar)

        PT.live("a"; io, transient = true) do region
            PT.finish!(bar)
        end

        @test PT.element(bar).content.done
        @test isempty(PT._LIVE_REGIONS)
        @test isempty(take!(io))

        # The final line keeps the bar as long as it is while running; it does not fill
        # the terminal. It is shorter only because the remaining time is no longer shown.
        cells = line -> count(c -> c in ('━', '╺'), line)

        bar = PT.start!(PT.ProgressBar(; total = 2, description = "Width", io))
        lines, _ = PT._live__frame(PT._live__active_region(io))
        running = String(only(lines))

        PT.finish!(bar)
        final = chomp(String(take!(io)))

        @test cells(final) == cells(running) > 0
        @test textwidth(final) < textwidth(running) < 80

        # Several bars share the region owned by the package and are stacked.
        a = PT.start!(PT.ProgressBar(; total = 2, description = "first", io))
        b = PT.start!(PT.ProgressBar(; total = 2, description = "second", io))

        region = PT._live__active_region(io)
        @test region._automatic
        @test region._states == [a, b]

        lines, _ = PT._live__frame(region)
        @test length(lines) == 2
        @test occursin("first", String(lines[1]))
        @test occursin("second", String(lines[2]))

        PT.finish!(a)
        @test region._states == [b]
        @test length(PT._LIVE_REGIONS) == 1

        PT.finish!(b)
        @test isempty(PT._LIVE_REGIONS)

        output = String(take!(io))
        @test occursin("first", output)
        @test occursin("second", output)
    end

    @testset "Placed in a View" begin
        io  = IOBuffer()
        bar = PT.ProgressBar(; total = 4, description = "Work", io)

        PT.live(; io, live_options(; display_size = (10, 40), unicode = false)...) do region
            PT.set_view!(region) do
                PT.VStack(PT.Rule("Sim"), bar)
            end

            take!(io)

            # Advancing the bar draws the region of the user; no other region is created.
            PT.next!(bar)
            @test length(PT._LIVE_REGIONS) == 1
            @test isnothing(bar._region)

            # Only the line of the bar changed; hence, the rule is not written again.
            output = String(take!(io))
            @test !occursin("- Sim -", output)
            @test occursin("Work ###", output)
            @test occursin(" 25%", output)

            for k in PT.progress(2:4; bar)
            end

            @test occursin("100%", String(take!(io)))
        end

        @test isempty(PT._LIVE_REGIONS)
        @test_throws ArgumentError PT.progress(1:3; bar, description = "x")
    end

    @testset "Iterator" begin
        io = IOBuffer()

        # The total comes from the length when it is known.
        @test PT.progress(1:5; io).bar.total == 5
        @test PT.progress([1 2; 3 4]; io).bar.total == 4
        @test isnothing(PT.progress(Iterators.cycle(1:2); io).bar.total)
        @test PT.progress(1:5; io, total = 9).bar.total == 9

        # An empty iterable finishes immediately.
        p = PT.progress(Int[]; io, transient = true)
        @test isempty(collect(p))
        @test PT.element(p.bar).content.done

        @test collect(PT.progress(1:3; io, transient = true)) == [1, 2, 3]
        @test isempty(take!(io))
        @test isempty(PT._LIVE_REGIONS)
    end

    @testset "Spinner" begin
        io      = IOBuffer()
        spinner = PT.Spinner(; description = "Loading", io)

        @test isempty(PT._LIVE_REGIONS)
        @test sprint(show, spinner) == "Spinner(\"Loading\")"
        @test isnothing(PT.element(spinner).content.total)

        @test PT.start!(spinner) === spinner
        @test length(PT._LIVE_REGIONS) == 1

        PT.finish!(spinner)
        @test isempty(PT._LIVE_REGIONS)

        output = String(take!(io))
        @test occursin("Loading", output)
        @test !occursin('\e', output)

        # A spinner shown by itself on a terminal animates in the background.
        frames = PT.default_element_theme(PT.ProgressFormat).spinner_frames
        line   = el -> render_string(el; display_size = (24, 20))

        @test startswith(line(PT.ProgressLine(; elapsed = 0.0)), frames[1])
        @test startswith(line(PT.ProgressLine(; elapsed = 0.25)), frames[3])
        @test startswith(line(PT.ProgressLine(; elapsed = 1.05)), frames[1])
        @test startswith(line(PT.ProgressLine(; elapsed = 1.0, done = true)), "✔")
    end
end
