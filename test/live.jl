## Description #############################################################################
#
# Tests of the live regions. The sessions run on an `IOBuffer` with a fake display size,
# which records the control sequences.
#
############################################################################################

"""
    live_options(; kwargs...) -> NamedTuple

Return the keywords for a live session on a buffer that behaves as an interactive terminal
with 10 lines and 30 columns, without throttling. The keywords override these defaults.
"""
function live_options(; kwargs...)
    return (;
        interactive = true,
        display_size = (10, 30),
        color = false,
        unicode = true,
        min_interval = 0,
        kwargs...,
    )
end

@testset "Live Regions" verbose = true begin
    @testset "Control Sequences" begin
        io     = IOBuffer()
        region = PT.start_live("one"; io, live_options()...)

        # The cursor is hidden and the first frame is drawn.
        @test String(take!(io)) == "\e[?25l\rone\e[K\n\e[J"
        @test sprint(show, region) == "LiveRegion(active)"

        # A new frame overwrites the previous one from its top.
        PT.update!(region, "two\nlines")
        @test String(take!(io)) == "\e[1A\rtwo\e[K\nlines\e[K\n\e[J"

        # A shorter frame erases what is left of the taller one.
        PT.update!(region, "short")
        @test String(take!(io)) == "\e[2A\rshort\e[K\n\e[J"

        # The last frame stays on screen and the cursor is shown again.
        PT.stop!(region)
        @test String(take!(io)) == "\e[1A\rshort\e[K\n\e[J\e[?25h"
        @test sprint(show, region) == "LiveRegion(stopped)"

        # Nothing happens after the session ends.
        PT.stop!(region)
        PT.update!(region, "ignored")
        PT.redraw!(region; force = true)
        @test isempty(take!(io))
        @test isempty(PT._LIVE_REGIONS)
    end

    @testset "Transient" begin
        io     = IOBuffer()
        region = PT.start_live("gone"; io, live_options(; transient = true)...)
        take!(io)

        PT.stop!(region)
        @test String(take!(io)) == "\e[1A\r\e[J\e[?25h"
    end

    @testset "Printing Above" begin
        io     = IOBuffer()
        region = PT.start_live(PT.Panel("live"); io, live_options()...)
        take!(io)

        # The output replaces the region, which is drawn again below it.
        pretty_terminal(io, "permanent")
        @test String(take!(io)) ==
            "\e[3A\r\e[Jpermanent\n╭──────╮\e[K\n│ live │\e[K\n╰──────╯\e[K\n\e[J"

        # The output is rendered with the options of the region.
        pretty_terminal(IOContext(io, :color => true), PT.Rule())
        @test occursin("─"^30 * "\n", String(take!(io)))

        PT.stop!(region)
        take!(io)

        # Without a region the output is written as usual.
        pretty_terminal(io, "after"; unicode = true)
        @test String(take!(io)) == "after\n"
    end

    @testset "View Function" begin
        io    = IOBuffer()
        count = Ref(0)

        PT.live(; io, live_options()...) do region
            @test String(take!(io)) == "\e[?25l\r\e[J"

            PT.update!(region) do
                count[] += 1
                "frame $(count[])"
            end

            @test String(take!(io)) == "\rframe 1\e[K\n\e[J"

            PT.redraw!(region)
            @test String(take!(io)) == "\e[1A\rframe 2\e[K\n\e[J"

            # Both argument orders are accepted.
            PT.update!(region, () -> PT.Rule("r"; width = PT.Fixed(7)))
            @test String(take!(io)) == "\e[1A\r─ r ───\e[K\n\e[J"
        end

        @test endswith(String(take!(io)), "\e[?25h")
    end

    @testset "Throttling" begin
        io     = IOBuffer()
        region = PT.start_live("0"; io, live_options(; min_interval = 3600)...)
        take!(io)

        # Requests that arrive before the minimum interval draw nothing.
        for k in 1:100
            PT.update!(region, "$k")
        end

        @test isempty(take!(io))

        PT.redraw!(region; force = true)
        @test String(take!(io)) == "\e[1A\r100\e[K\n\e[J"

        # The last element is always shown at the end.
        PT.update!(region, "final")
        PT.stop!(region)
        @test occursin("final", String(take!(io)))
    end

    @testset "Height Limit" begin
        io   = IOBuffer()
        tall = join(("line $k" for k in 1:10), "\n")

        PT.live(tall; io, live_options(; display_size = (5, 30))...) do region
            output = String(take!(io))

            # One line is left for the cursor, and the last line shown is a marker.
            @test count("\e[K\n", output) == 4
            @test occursin("line 3", output)
            @test !occursin("line 4", output)
            @test occursin("… (7 more lines)", output)
        end
    end

    @testset "Changed Lines Only" begin
        io     = IOBuffer()
        region = PT.start_live("a\nb\nc"; io, live_options()...)
        take!(io)

        # Nothing is written for a frame equal to the one on screen.
        PT.update!(region, "a\nb\nc")
        PT.redraw!(region)
        @test isempty(take!(io))

        # Only the line that changed is written; the others are skipped with a line break.
        PT.update!(region, "a\nB\nc")
        @test String(take!(io)) == "\e[3A\r\nB\e[K\n\n\e[J"

        # A forced draw writes every line again, which repairs a garbled region.
        PT.redraw!(region; force = true)
        @test String(take!(io)) == "\e[3A\ra\e[K\nB\e[K\nc\e[K\n\e[J"

        # Output printed above invalidates the whole region.
        pretty_terminal(io, "above")
        @test String(take!(io)) == "\e[3A\r\e[Jabove\na\e[K\nB\e[K\nc\e[K\n\e[J"

        # The final draw writes every line.
        PT.stop!(region)
        @test String(take!(io)) == "\e[3A\ra\e[K\nB\e[K\nc\e[K\n\e[J\e[?25h"

        # A line that takes all the columns is not followed by the erase sequence, which
        # would delete its last character in many terminals.
        io     = IOBuffer()
        region = PT.start_live("12345\nab"; io, live_options(; display_size = (10, 5))...)
        @test String(take!(io)) == "\e[?25l\r12345\nab\e[K\n\e[J"

        PT.update!(region, "54321\nab")
        @test String(take!(io)) == "\e[2A\r54321\n\n\e[J"

        PT.stop!(region)
        take!(io)
    end

    @testset "Height Offered to the Content" begin
        io = IOBuffer()

        # The region offers the height of the terminal, minus the line of the cursor, to
        # content whose height is `Fill` or `Fraction`.
        PT.live(
            PT.Panel("x"; height = PT.Fill()); io, live_options(; display_size = (8, 20))...
        ) do region
            @test count("\e[K\n", String(take!(io))) == 7

            PT.update!(region, PT.Panel("x"; height = PT.Fraction(1 // 2)))
            take!(io)
            PT.redraw!(region; force = true)
            @test count("\e[K\n", String(take!(io))) == 3

            # Content that fits itself is not stretched.
            PT.update!(region, PT.Panel("x"))
            take!(io)
            PT.redraw!(region; force = true)
            @test count("\e[K\n", String(take!(io))) == 3
        end

        take!(io)

        # A dashboard that takes the whole terminal. A container passes the height on to
        # its children only if its own height is `Fill`.
        view = PT.VStack(
            PT.Rule("Top"),
            PT.Panel("body"; height = PT.Fill(), width = PT.Fill()),
            "status";
            width = PT.Fill(),
            height = PT.Fill(),
        )

        PT.live(view; io, live_options(; display_size = (10, 20))...) do region
            output = String(take!(io))
            # Every line but the last takes all the columns; hence, only the last one is
            # followed by the erase sequence.
            @test count('\n', output) == 9
            @test count("\e[K\n", output) == 1
            @test occursin("status\e[K\n\e[J", output)
        end
    end

    @testset "Resize" begin
        # The display size is read again for every frame.
        io = ResizableIO(IOBuffer(), (10, 20))
        view = PT.VStack(PT.Rule(), "text"; width = PT.Fill())

        region = PT.start_live(
            view; io, interactive = true, color = false, unicode = true, min_interval = 0
        )

        @test String(take!(io.buffer)) == "\e[?25l\r" * "─"^20 * "\ntext\e[K\n\e[J"

        # In a wider terminal the frame is drawn again from its top.
        io.size = (10, 30)
        PT.redraw!(region)
        @test String(take!(io.buffer)) == "\e[2A\r\e[J" * "─"^30 * "\ntext\e[K\n\e[J"

        # In a narrower terminal the lines on screen were wrapped: the 30-column rule now
        # takes three rows of 12 columns, so the cursor moves up four rows.
        io.size = (10, 12)
        PT.redraw!(region)
        @test String(take!(io.buffer)) == "\e[4A\r\e[J" * "─"^12 * "\ntext\e[K\n\e[J"

        # A transient region is erased with the same care.
        PT.stop!(region)
        take!(io.buffer)

        region = PT.start_live(
            PT.Rule();
            io,
            interactive = true,
            transient = true,
            color = false,
            unicode = true,
        )
        take!(io.buffer)
        io.size = (10, 5)
        PT.stop!(region)
        @test String(take!(io.buffer)) == "\e[3A\r\e[J\e[?25h"
    end

    @testset "One Region per Stream" begin
        io = IOBuffer()

        PT.live("a"; io, live_options()...) do region
            @test_throws ArgumentError PT.start_live("b"; io, live_options()...)
            @test_throws ArgumentError PT.start_live(
                "b"; io = IOContext(io, :color => true), live_options()...
            )

            # Another stream is independent.
            other = PT.start_live("b"; io = IOBuffer(), live_options()...)
            PT.stop!(other)
        end

        @test isempty(PT._LIVE_REGIONS)
        @test_throws ArgumentError PT.start_live("a"; io, min_interval = -1)
        @test_throws ArgumentError PT.start_live("a"; io, refresh_rate = 0)
        @test isempty(PT._LIVE_REGIONS)
    end

    @testset "Stop the Region of a Stream" begin
        io = IOBuffer()

        # Nothing happens without a region.
        @test isnothing(PT.stop!(io))
        @test isempty(take!(io))

        # The region is found through the wrappers of the stream, and it can be stopped
        # again by its owner.
        region = PT.start_live("a"; io, live_options()...)
        other  = PT.start_live("b"; io = IOBuffer(), live_options()...)
        @test isnothing(PT.stop!(IOContext(io, :color => true)))
        @test endswith(String(take!(io)), "\e[?25h")
        @test isnothing(PT.stop!(region))
        @test isempty(take!(io))

        # The regions of the other streams stay open.
        @test only(values(PT._LIVE_REGIONS)) === other
        PT.stop!(other)
        @test isempty(PT._LIVE_REGIONS)

        # The error about a second region tells how to close the first one.
        PT.start_live("a"; io, live_options()...)
        err = try
            PT.start_live("b"; io, live_options()...)
        catch e
            e
        end

        @test occursin("PrettyTerminals.stop!(io)", err.msg)
        PT.stop!(io)
        @test isempty(PT._LIVE_REGIONS)
    end

    @testset "Restoration" begin
        io = IOBuffer()

        # The terminal is restored even if the body throws or is interrupted.
        @test_throws ErrorException PT.live("a"; io, live_options()...) do region
            error("failure")
        end

        @test endswith(String(take!(io)), "\e[?25h")
        @test isempty(PT._LIVE_REGIONS)

        @test_throws InterruptException PT.live("a"; io, live_options()...) do region
            throw(InterruptException())
        end

        @test endswith(String(take!(io)), "\e[?25h")
        @test isempty(PT._LIVE_REGIONS)

        # A view that fails does not leave the region behind, whether it fails in the first
        # frame, in the last one, or in a stream without cursor movement.
        for (failing_frame, interactive) in ((1, true), (2, true), (1, false))
            frames = 0
            view() = (frames += 1) == failing_frame ? error("failure") : "a"

            @test_throws ErrorException PT.live(
                region -> nothing, view; io, live_options()..., interactive
            )

            output = String(take!(io))
            @test interactive ? endswith(output, "\e[?25h") : isempty(output)
            @test isempty(PT._LIVE_REGIONS)
        end

        # The region can be stopped even if its view started to fail.
        region = PT.start_live("a"; io, live_options()...)
        region._view = () -> error("failure")
        @test_throws ErrorException PT.stop!(region)
        @test isempty(PT._LIVE_REGIONS)
        @test isnothing(PT.stop!(region))
        take!(io)

        # The result of the body is returned.
        @test PT.live(region -> 42, "a"; io, live_options()...) == 42

        # The exit hook shows the cursor of the sessions that were never stopped.
        region = PT.start_live("a"; io, live_options()...)
        take!(io)
        PT._live__restore_all()
        @test String(take!(io)) == "\e[?25h"
        PT.stop!(region)
    end

    @testset "Not Interactive" begin
        io = IOBuffer()

        PT.live(PT.Panel("a"); io, color = false, unicode = true) do region
            # Updates are skipped and permanent output is written as ordinary lines.
            PT.update!(region, PT.Panel("b"))
            PT.redraw!(region; force = true)
            @test isempty(take!(io))

            pretty_terminal(io, "log line")
            @test String(take!(io)) == "log line\n"
        end

        # The final frame is printed once, with no control sequences.
        @test String(take!(io)) == "╭───╮\n│ b │\n╰───╯\n"

        PT.live(PT.Panel("a"); io, transient = true, color = false) do region
        end

        @test isempty(take!(io))
    end

    @testset "Background Refresh" begin
        io    = IOBuffer()
        count = Ref(0)
        view  = () -> (count[] += 1; "frame")

        PT.live(
            view; io, live_options(; auto_refresh = true, refresh_rate = 50)...
        ) do region
            sleep(0.3)
        end

        # The view was evaluated without any call from this task.
        @test count[] >= 4

        # The timer is stopped with the session.
        final = count[]
        sleep(0.1)
        @test count[] == final
    end

    @testset "Output Capture" begin
        io = IOBuffer()
        original_stdout = stdout
        original_stderr = stderr

        PT.live("live"; io, live_options(; capture_output = true)...) do region
            @test stdout !== original_stdout
            take!(io)
            println("raw output")
            println(stderr, "raw error")
            pretty_terminal("rendered")
        end

        output = String(take!(io))

        # What is written to the standard streams appears above the region.
        @test occursin("\e[Jraw output\nlive\e[K\n", output)
        @test occursin("\e[Jraw error\nlive\e[K\n", output)
        @test occursin("\e[Jrendered\nlive\e[K\n", output)
        @test isempty(PT._LIVE_REGIONS)

        # The standard streams are restored.
        @test stdout === original_stdout
        @test stderr === original_stderr
    end

    @testset "Theme" begin
        io    = IOBuffer()
        theme = PT.Theme(; panel_format = PT.PanelFormat(; border = :double))

        # The theme in effect when the session starts is used for every frame.
        region = PT.with_theme(theme) do
            PT.start_live(PT.Panel("x"); io, live_options()...)
        end

        @test occursin("╔", String(take!(io)))
        PT.update!(region, PT.Panel("y"))
        @test occursin("║ y ║", String(take!(io)))
        PT.stop!(region)
    end
end
