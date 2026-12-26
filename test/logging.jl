## Description #############################################################################
#
# Tests of the logger, the log buffer, and the progress records.
#
############################################################################################

"""
    logger_options(; kwargs...) -> NamedTuple

Return the keywords for a logger whose output does not depend on the environment or on the
clock: 60 columns, no color, Unicode, and a constant time. The keywords override these
defaults.
"""
function logger_options(; kwargs...)
    return (;
        display_size = (24, 60),
        color = false,
        unicode = true,
        time_source = () -> 12.5,
        kwargs...,
    )
end

@testset "Logging" verbose = true begin
    @testset "Records" begin
        io     = IOBuffer()
        logger = PT.PrettyLogger(io; logger_options()...)

        with_logger(logger) do
            @info "Propagation started" orbit = :sso step = 0.5
        end

        @test String(take!(io)) ==
            "12.5 s Info    Propagation started\n" *
              "               ├ orbit: sso\n" *
              "               └ step: 0.5\n"

        with_logger(logger) do
            @warn "Plain"
            @error "Failure" code = 3
        end

        @test String(take!(io)) ==
            "12.5 s Warning Plain\n12.5 s Error   Failure\n               └ code: 3\n"

        # Messages that are not strings are shown as text.
        with_logger(logger) do
            @info :symbol
        end

        @test String(take!(io)) == "12.5 s Info    symbol\n"
        @test sprint(show, logger) == "PrettyLogger(min_level = Info)"
    end

    @testset "Levels" begin
        io = IOBuffer()

        with_logger(PT.PrettyLogger(io; logger_options()...)) do
            @debug "hidden"
            @info "shown"
        end

        @test String(take!(io)) == "12.5 s Info    shown\n"

        with_logger(PT.PrettyLogger(io; logger_options(; min_level = Logging.Debug)...)) do
            @debug "shown"
        end

        @test String(take!(io)) == "12.5 s Debug   shown\n"

        with_logger(PT.PrettyLogger(io; logger_options(; min_level = Logging.Error)...)) do
            @warn "hidden"
            @logmsg LogLevel(3000) "custom"
        end

        @test String(take!(io)) == "12.5 s LogLevel(3000) custom\n"
    end

    @testset "Time" begin
        io = IOBuffer()

        # The reserved key overrides the time source and is not shown as a pair.
        with_logger(PT.PrettyLogger(io; logger_options()...)) do
            @info "Event" _time = 7.25 k = 1
        end

        @test String(take!(io)) == "7.25 s Info    Event\n               └ k: 1\n"

        # The time source is evaluated for each record.
        clock = Ref(0.0)

        with_logger(
            PT.PrettyLogger(io; logger_options(; time_source = () -> clock[])...)
        ) do
            clock[] = 1.0
            @info "a"
            clock[] = 2.0
            @info "b"
        end

        @test String(take!(io)) == "1.0 s Info    a\n2.0 s Info    b\n"

        # Without a time source the wall clock is used.
        with_logger(PT.PrettyLogger(io; logger_options(; time_source = nothing)...)) do
            @info "now"
        end

        @test occursin(r"^\d\d:\d\d:\d\d\.\d\d\d Info    now\n$", String(take!(io)))
    end

    @testset "Conventions" begin
        io = IOBuffer()

        with_logger(PT.PrettyLogger(io; logger_options()...)) do
            for k in 1:5
                @info "limited" maxlog = 2
            end
        end

        # The record is shown only twice, and `maxlog` is not a pair.
        @test String(take!(io)) == "12.5 s Info    limited\n"^2

        with_logger(PT.PrettyLogger(io; logger_options()...)) do
            try
                error("boom")
            catch e
                @error "Failed" exception = (e, catch_backtrace())
            end

            @error "Bare" exception = ArgumentError("bad")
        end

        output = String(take!(io))

        @test occursin("12.5 s Error   Failed\n               └ exception:\n", output)
        @test occursin("                   boom\n", output)
        @test occursin("                   Stacktrace:\n", output)
        @test occursin("└ exception: ArgumentError: bad\n", output)
    end

    @testset "Format and Style" begin
        io     = IOBuffer()
        format = PT.LogFormat(; arrangement = :inline, show_source = true)

        with_logger(PT.PrettyLogger(io; logger_options(; format)...)) do
            @info "msg" a = 1
        end

        @test occursin(
            r"^12\.5 s Info    msg \(a: 1\) @ Main logging\.jl:\d+\n$", String(take!(io))
        )

        with_logger(PT.PrettyLogger(io; logger_options(; unicode = false)...)) do
            @info "msg" a = 1
        end

        @test String(take!(io)) == "12.5 s Info    msg\n               ` a: 1\n"

        with_logger(PT.PrettyLogger(io; logger_options(; color = true)...)) do
            @info "msg"
        end

        @test occursin('\e', String(take!(io)))
    end

    @testset "Above a Live Region" begin
        io = IOBuffer()

        PT.live("live"; io, live_options()...) do region
            take!(io)

            with_logger(PT.PrettyLogger(io; logger_options()...)) do
                @info "Checkpoint" k = 2
            end

            @test String(take!(io)) ==
                "\e[1A\r\e[J12.5 s Info    Checkpoint\n               └ k: 2\nlive\e[K\n\e[J"
        end
    end

    @testset "Buffer and View" begin
        buffer = PT.LogBuffer(3)

        @test isempty(buffer)
        @test sprint(show, buffer) == "LogBuffer(0/3)"
        @test_throws ArgumentError PT.LogBuffer(0)

        io = IOBuffer()

        with_logger(PT.PrettyLogger(io; logger_options(; buffer)...)) do
            for k in 1:5
                @info "Step $k"
            end
        end

        # Nothing is printed, and only the latest records are kept.
        @test isempty(take!(io))
        @test length(buffer) == 3
        @test [String(r.content) for r in collect(buffer)] == ["Step 3", "Step 4", "Step 5"]

        # The view is a snapshot of the buffer.
        view = PT.LogView(buffer; height = PT.Fixed(2))
        push!(buffer, PT.LogRecord(:info, "Step 6"))

        @test render_string(view) == "12.5 s Info    Step 4\n12.5 s Info    Step 5\n"
        @test render_string(PT.LogView(buffer; height = PT.Fixed(1))) == "Info    Step 6\n"
        @test render_string(PT.LogView(PT.LogBuffer())) == "\n"^8

        empty!(buffer)
        @test isempty(buffer)

        # A record stored while a region is active requests a draw.
        PT.live(; io, live_options()...) do region
            PT.set_view!(() -> PT.LogView(buffer; height = PT.Fixed(1)), region)
            take!(io)

            with_logger(PT.PrettyLogger(io; logger_options(; buffer)...)) do
                @info "dashboard"
            end

            @test occursin("12.5 s Info    dashboard", String(take!(io)))
        end
    end

    @testset "Measurements Kept in a Live Region" begin
        io      = IOBuffer()
        buffer  = PT.LogBuffer(50)
        options = (; display_size = (24, 80), color = false, unicode = true)

        # The width of the panel depends on the measurement of every record.
        view() = PT.Panel(PT.LogView(buffer; width = PT.Fit(), height = PT.Fixed(4)))

        PT.live(view; io, interactive = true, options...) do region
            frame() = [String(l) for l in first(PT._live__frame(region))]
            fresh() = split(chomp(pretty_terminal(String, view(); options...)), '\n')
            records = region._measurements.records

            # The frames are the same as those without anything kept, also while the
            # longest records enter and leave the buffer.
            for k in 1:400
                text = k % 60 == 0 ? "A much longer record $k" : "Step $k"
                push!(buffer, PT.LogRecord(:info, text, ["k" => k]))
                k % 7 == 0 && @test frame() == fresh()
            end

            @test 50 <= length(records) <= 200

            # Records that share the vector of pairs are not mixed up.
            @test frame() == fresh()
            pairs = last(collect(buffer)).pairs
            count = length(records)

            for text in ("a", "a record that is longer than all the others")
                record = PT.LogRecord(:info, text)
                push!(
                    buffer,
                    PT.LogRecord(
                        record.content,
                        record.layout,
                        record.format,
                        record.style,
                        record.level,
                        pairs,
                        nothing,
                        nothing,
                    ),
                )
                @test frame() == fresh()
            end

            @test length(records) == count

            # Elements can refer to data that changes; hence, they are always measured.
            data = ["a"]
            push!(
                buffer, PT.LogRecord(:info, "", ["table" => PT.Table(reshape(data, 1, 1))])
            )
            @test frame() == fresh()
            data[1] = "a cell that is much wider than any one of the other records"
            @test frame() == fresh()

            # Another theme discards what was measured with the previous one.
            labels = [Logging.Info => "Information"]
            theme  = PT.Theme(; log_format = PT.LogFormat(; level_labels = labels))

            PT.with_theme(theme) do
                @test frame() == fresh()
            end

            @test frame() == fresh()
        end
    end

    @testset "Progress Records" begin
        io     = IOBuffer()
        logger = PT.PrettyLogger(io; logger_options()...)

        @test !isnothing(PT._PROGRESS_PARSER[])
        @test isempty(PT.progress_bars(logger))

        with_logger(logger) do
            @withprogress name = "Monte Carlo" begin
                for i in 1:4
                    @logprogress i / 4

                    bars = PT.progress_bars(logger)
                    @test length(bars) == 1
                    @test bars[1].description == "Monte Carlo"
                    @test bars[1]._count == i / 4
                    @test bars[1].total == 1
                end
            end

            # The bar is removed when the progress ends.
            @test isempty(PT.progress_bars(logger))

            # Ordinary records are not affected.
            @info "after"
        end

        # A bar driven by records behaves as any other bar: its final line stays.
        output = String(take!(io))

        @test occursin(
            r"^✔ Monte Carlo ━+ 100% \d\d:\d\d\n12\.5 s Info    after\n$", output
        )
        @test isempty(PT._LIVE_REGIONS)

        # Nested progress is indented under its parent.
        with_logger(logger) do
            @withprogress name = "outer" begin
                @logprogress 0.5

                @withprogress name = "inner" begin
                    @logprogress 0.25

                    bars = PT.progress_bars(logger)
                    @test [b.description for b in bars] == ["outer", "  inner"]
                end

                @test [b.description for b in PT.progress_bars(logger)] == ["outer"]
            end
        end

        output = String(take!(io))

        @test occursin(
            r"^✔   inner ━+ 100% \d\d:\d\d\n✔ outer ━+ 100% \d\d:\d\d\n$", output
        )
        @test isempty(PT._LIVE_REGIONS)

        # The open format with the `progress` key is also recognized.
        with_logger(logger) do
            @info "manual" progress = 0.3 _id = :manual
            @test only(PT.progress_bars(logger))._count == 0.3
            @info "manual" progress = "done" _id = :manual
            @test isempty(PT.progress_bars(logger))
        end

        @test occursin(r"^✔ manual ━+ 100% \d\d:\d\d\n$", String(take!(io)))

        # The bars can be placed in the view of a live region.
        PT.live(; io, live_options(; display_size = (10, 50))...) do region
            PT.set_view!(() -> PT.VStack("status", PT.progress_bars(logger)...), region)
            take!(io)

            with_logger(logger) do
                @withprogress name = "Placed" begin
                    @logprogress 0.5
                    output = String(take!(io))
                    @test occursin("Placed", output)
                    @test occursin(" 50%", output)
                end
            end
        end

        @test isempty(PT._LIVE_REGIONS)
    end
end
