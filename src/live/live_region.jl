## Description #############################################################################
#
# Live region: an area of the terminal that is redrawn in place.
#
############################################################################################

public LiveRegion, live, start_live, stop!, update!, set_view!, redraw!

"""
    mutable struct _KeptMeasurements

Measurements of the log records of a live region. They are kept between the frames, because
a pane with many records would otherwise measure all of them in every frame.

# Fields

- `records::IdDict{Any, Any}`: Each record and its measurement, keyed by the vector with the
    pairs of the record.
- `num_used::Int`: Number of records measured since the last frame started.
- `theme::Union{Nothing, Theme}`: Theme with which the records were measured.
- `unicode::Bool`: Whether the records were measured with Unicode characters.
"""
mutable struct _KeptMeasurements
    const records::IdDict{Any, Any}
    num_used::Int
    theme::Union{Nothing, Theme}
    unicode::Bool
end

_KeptMeasurements() = _KeptMeasurements(IdDict{Any, Any}(), 0, nothing, false)

"""
    mutable struct LiveRegion

Area at the bottom of the terminal output that is redrawn in place. It is created by
[`start_live`](@ref) or [`live`](@ref) and must not be constructed or modified directly.

A region shows a *view*: either one immutable element, replaced with
[`update!`](@ref), or a function that returns the element to draw each frame, set with
[`set_view!`](@ref). There is at most one region per output stream; several live things
share it by being composed in the view. While a region is active, everything printed by
[`pretty_terminal`](@ref) and by [`PrettyLogger`](@ref) to the same stream appears above
it.
"""
mutable struct LiveRegion
    # == Private Fields ====================================================================

    # Stream on which the region is drawn.
    const _io::IO

    # Lock that serializes every write to the stream and every change of the state.
    const _lock::ReentrantLock

    # Element to draw, a function that returns it, or `nothing`.
    _view::Any

    # Whether the session is running.
    _active::Bool

    # Lines of the frame currently on screen, as they were written, and their display
    # widths.
    const _frame::Vector{String}
    const _widths::Vector{Int}

    # Number of columns of the terminal when the frame was drawn.
    _columns::Int

    # Time of the last draw, as returned by `time()`.
    _last_draw::Float64

    # Whether the region must be erased when the session ends.
    const _transient::Bool

    # Minimum time between two draws that are not forced. [s]
    const _min_interval::Float64

    # Whether the stream supports cursor movement.
    const _interactive::Bool

    # Options passed to the render context of each frame.
    const _display_size::Union{Nothing, Tuple{Int, Int}}
    const _color::Union{Nothing, Bool, Symbol}
    const _unicode::Union{Nothing, Bool}
    const _theme::Union{Nothing, Theme}

    # Timer of the background refresh, if enabled.
    _timer::Union{Nothing, Timer}

    # State of the output capture, if enabled.
    _capture::Any

    # Whether the region was created by the package to show progress states that have no
    # region of their own, and those states.
    const _automatic::Bool
    const _states::Vector{Any}

    # Measurements of the log records shown in the region.
    const _measurements::_KeptMeasurements
end

function Base.show(io::IO, region::LiveRegion)
    print(io, "LiveRegion(", region._active ? "active" : "stopped", ")")
    return nothing
end

"""
    start_live([view]; kwargs...) -> LiveRegion

Start a live session and return its region. `view` is the element to show first, or a
function without arguments that returns the element to draw each frame; it can be omitted
and set later with [`update!`](@ref) or [`set_view!`](@ref).

The session must be ended with [`stop!`](@ref). Prefer [`live`](@ref), which guarantees
that the terminal is restored.

# Keywords

- `io::IO`: Stream on which the region is drawn.
    (**Default**: `stdout`)
- `transient::Bool`: If `true`, the region is erased when the session ends; otherwise the
    last frame stays on screen.
    (**Default**: `false`)
- `min_interval::Real`: Minimum time between two draws, in seconds. Draw requests that
    arrive earlier are skipped, which makes very frequent updates cheap.
    (**Default**: 0.1)
- `auto_refresh::Bool`: If `true`, a background task also redraws the region
    periodically, which keeps clocks and animations moving between updates. The task runs
    only when the calling code yields to the scheduler.
    (**Default**: `false`)
- `refresh_rate::Real`: Number of draws per second of the background task.
    (**Default**: 10)
- `capture_output::Bool`: If `true`, `stdout` and `stderr` are redirected for the duration
    of the session and what is written to them appears above the region. This affects the
    whole process.
    (**Default**: `false`)
- `interactive::Union{Nothing, Bool}`: Whether the stream supports cursor movement.
    `nothing` detects it. On a stream that is not interactive nothing is redrawn: the last
    frame is printed once when the session ends.
    (**Default**: `nothing`)
- `display_size`, `color`, `unicode`, `theme`: Same as in [`pretty_terminal`](@ref). The
    display size is read again for every frame unless it is given.

# Extended help

## Throws

- `ArgumentError`: If there is already a live region on `io`.

## Examples

```julia
region = start_live(Panel("Starting"))
update!(region, Panel("Running"))
stop!(region)
```
"""
function start_live(
    @nospecialize(view = nothing);
    io::IO = stdout,
    transient::Bool = false,
    min_interval::Real = 0.1,
    auto_refresh::Bool = false,
    refresh_rate::Real = 10,
    capture_output::Bool = false,
    interactive::Union{Nothing, Bool} = nothing,
    display_size::Union{Nothing, Tuple{Integer, Integer}} = nothing,
    color::Union{Nothing, Bool, Symbol} = nothing,
    unicode::Union{Nothing, Bool} = nothing,
    theme::Union{Nothing, Theme} = nothing,
)
    return _live__start(
        io,
        view;
        automatic = false,
        transient,
        min_interval,
        auto_refresh,
        refresh_rate,
        capture_output,
        interactive,
        display_size,
        color,
        unicode,
        theme,
    )
end

"""
    live(f::Function, [view]; kwargs...) -> Any

Run `f(region)` inside a live session and return its result. The session is started as in
[`start_live`](@ref), with the same `view` and keywords, and is always ended, even if `f`
throws or is interrupted, so the terminal is left usable.

# Extended help

## Examples

```julia
live(Panel("Starting")) do region
    for k in 1:100
        update!(region, Panel("Step \$k"))
    end
end

bar = ProgressBar(; total = 100)

live() do region
    set_view!(region) do
        VStack(Rule("Simulation"), bar)
    end

    for k in 1:100
        next!(bar)
    end
end
```
"""
function live(f::Function, @nospecialize(view = nothing); kwargs...)
    region = start_live(view; kwargs...)

    try
        return f(region)
    finally
        stop!(region)
    end
end

"""
    update!(region::LiveRegion, el) -> Nothing

Replace what the `region` shows with `el`, an element or anything that
[`element`](@ref) can convert, and request a draw. The call is cheap when repeated very
often, because draws closer than the minimum interval of the region are skipped; the last
element is always shown when the session ends.
"""
function update!(region::LiveRegion, @nospecialize(el))
    converted = element(el)

    @lock region._lock begin
        region._view = converted
    end

    redraw!(region)

    return nothing
end

"""
    set_view!(f::Function, region::LiveRegion) -> Nothing
    set_view!(region::LiveRegion, f::Function) -> Nothing

Make the `region` call `f()` to obtain the element to draw each frame, and request a draw.
`f` must return an element or anything that [`element`](@ref) can convert; mutable states
such as a [`ProgressBar`](@ref) can be placed directly in the returned tree. It is called
with the lock of the region held, possibly from a background task, so it must be quick and
must not print.

# Extended help

## Examples

```julia
set_view!(region) do
    HStack(status_panel(sim), VStack(bar_a, bar_b); gap = 2)
end
```
"""
function set_view!(f::Function, region::LiveRegion)
    @lock region._lock begin
        region._view = f
    end

    redraw!(region)

    return nothing
end

set_view!(region::LiveRegion, f::Function) = set_view!(f, region)

"""
    redraw!(region::LiveRegion; kwargs...) -> Nothing

Request a draw of the `region`. Nothing happens if the session has ended.

# Keywords

- `force::Bool`: If `true`, the region is drawn even if the minimum interval since the
    last draw has not elapsed, and every line is written again, which repairs a region
    garbled by output that bypassed it. Otherwise only the lines that changed are written.
    (**Default**: `false`)
"""
function redraw!(region::LiveRegion; force::Bool = false)
    # NOTE: These unlocked reads keep the common case, a request that arrives too early,
    # as cheap as possible. A stale value only delays or repeats one draw.
    region._active || return nothing
    region._interactive || return nothing
    !force && (time() - region._last_draw) < region._min_interval && return nothing

    @lock region._lock begin
        region._active && _live__draw(region; full = force)
    end

    return nothing
end

"""
    stop!(region::LiveRegion) -> Nothing

End the live session of the `region` and restore the terminal. The last frame is drawn and
stays on screen, unless the region is transient, in which case it is erased. Calling it
again has no effect.
"""
function stop!(region::LiveRegion)
    # End what runs concurrently before taking the lock, because both may be waiting for
    # it.
    timer = region._timer
    isnothing(timer) || close(timer)
    _live__stop_capture!(region)

    # The view can fail when the last frame is drawn. The region must be released anyway;
    # otherwise, the cursor would stay hidden and no other region could use the stream.
    try
        @lock region._lock _live__finish!(region)
    finally
        _live__unregister!(region)
    end

    return nothing
end

"""
    stop!(io::IO = stdout) -> Nothing

End the live session that is open on the stream `io`, whoever started it. Use it to close a
region that was left behind, e.g. by a loop with [`progress`](@ref) that ended early. The
bars and spinners that were shown without a region of the user are removed from the screen.
Nothing happens if no region is open on `io`.
"""
function stop!(@nospecialize(io::IO = stdout))
    region = _live__active_region(io)
    isnothing(region) && return nothing

    # The states in a region owned by the package can still be running. They must forget the
    # region; otherwise, they would write to the stream when they finish.
    @lock region._lock begin
        foreach(state -> state._region = nothing, region._states)
        empty!(region._states)
    end

    return stop!(region)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

# Active regions, keyed by the stream on which they are drawn. A region may be registered
# under more than one stream when the output is captured.
const _LIVE_REGIONS = IdDict{Any, LiveRegion}()

# Key of the measurements kept by a live region in the cache of a render context.
const _KEPT_MEASUREMENTS = :prettyterminals_kept_measurements

# Lock that protects `_LIVE_REGIONS`.
const _LIVE_REGISTRY_LOCK = ReentrantLock()

"""
    _live__key(io::IO) -> IO

Return the stream that identifies `io` in the registry of live regions, which is the
stream itself without `IOContext` wrappers.
"""
_live__key(@nospecialize(io::IO)) = io isa IOContext ? _live__key(io.io) : io

"""
    _live__active_region(io::IO) -> Union{Nothing, LiveRegion}

Return the live region that is active on `io`, or `nothing` if there is none.
"""
function _live__active_region(@nospecialize(io::IO))
    # NOTE: This function is called for every output; hence, the registry is checked
    # without the lock first. An empty registry is by far the most common case.
    isempty(_LIVE_REGIONS) && return nothing

    return @lock _LIVE_REGISTRY_LOCK get(_LIVE_REGIONS, _live__key(io), nothing)
end

"""
    _live__start(io::IO, view; automatic::Bool, kwargs...) -> LiveRegion

Create, register, and draw a live region on `io` that shows `view`. The keyword `automatic`
tells whether the region is owned by the package to show progress states. The other keywords
are those of [`start_live`](@ref), with the same defaults.
"""
function _live__start(
    @nospecialize(io::IO),
    @nospecialize(view);
    automatic::Bool,
    transient::Bool = false,
    min_interval::Real = 0.1,
    auto_refresh::Bool = false,
    refresh_rate::Real = 10,
    capture_output::Bool = false,
    interactive::Union{Nothing, Bool} = nothing,
    display_size::Union{Nothing, Tuple{Integer, Integer}} = nothing,
    color::Union{Nothing, Bool, Symbol} = nothing,
    unicode::Union{Nothing, Bool} = nothing,
    theme::Union{Nothing, Theme} = nothing,
)
    min_interval < 0 && throw(ArgumentError("`min_interval` must not be negative."))
    refresh_rate <= 0 && throw(ArgumentError("`refresh_rate` must be greater than 0."))

    region = LiveRegion(
        io,
        ReentrantLock(),
        view isa Function || isnothing(view) ? view : element(view),
        true,
        String[],
        Int[],
        0,
        0.0,
        transient,
        Float64(min_interval),
        something(interactive, _context__detect_interactive(io)),
        isnothing(display_size) ? nothing : (Int(display_size[1]), Int(display_size[2])),
        color,
        unicode,
        # The view may be evaluated in another task; hence, the theme in effect now is
        # stored.
        something(theme, Some(_SCOPED_THEME[])),
        nothing,
        nothing,
        automatic,
        Any[],
        _KeptMeasurements(),
    )

    @lock _LIVE_REGISTRY_LOCK begin
        key = _live__key(io)

        haskey(_LIVE_REGIONS, key) && throw(
            ArgumentError(
                "There is already a live region on this stream. Compose everything " *
                "that must be shown in the view of a single region. If the open region " *
                "was left behind, e.g. by a `progress` loop that ended early, close it " *
                "with `PrettyTerminals.stop!(io)`, in which `io` defaults to `stdout`.",
            ),
        )

        _LIVE_REGIONS[key] = region
    end

    try
        if region._interactive
            # Hide the cursor for the duration of the session.
            write(io, "\e[?25l")
            redraw!(region; force = true)
        end

        capture_output && _live__start_capture!(region)
        auto_refresh && _live__start_timer!(region, refresh_rate)
    catch
        # The caller never receives this region; hence, it must be released here, without
        # the view that failed.
        region._view = nothing
        stop!(region)
        rethrow()
    end

    return region
end

"""
    _live__finish!(region::LiveRegion) -> Nothing

Draw the last frame of the `region`, show the cursor again, and mark the region as inactive,
which also happens if its view fails. The lock of the region must be held.
"""
function _live__finish!(region::LiveRegion)
    region._active || return nothing

    buf = IOBuffer()

    try
        if region._interactive
            if region._transient
                _live__erase(buf, region)
            else
                _live__draw(region; full = true)
            end
        elseif !region._transient
            # Streams without cursor movement receive only the final frame.
            lines, ctx = _live__frame(region)

            for l in lines
                _write_line(buf, l, ctx.color)
                print(buf, '\n')
            end
        end
    finally
        # Show the cursor again.
        region._interactive && print(buf, "\e[?25h")

        region._active = false
        empty!(region._frame)
        empty!(region._widths)
        write(region._io, take!(buf))
        flush(region._io)
    end

    return nothing
end

"""
    _live__unregister!(region::LiveRegion) -> Nothing

Remove every entry of the `region` from the registry of live regions.
"""
function _live__unregister!(region::LiveRegion)
    @lock _LIVE_REGISTRY_LOCK begin
        for key in collect(keys(_LIVE_REGIONS))
            _LIVE_REGIONS[key] === region && delete!(_LIVE_REGIONS, key)
        end
    end

    return nothing
end

"""
    _live__context(region::LiveRegion; kwargs...) -> RenderContext

Create the context of an output for the stream of the `region`. The keywords, which are those
of [`pretty_terminal`](@ref), override the options of the region if they are not `nothing`.
The images are always drawn with characters, because the lines of a region are redrawn.
"""
function _live__context(
    region::LiveRegion;
    display_size::Union{Nothing, Tuple{Integer, Integer}} = nothing,
    color::Union{Nothing, Bool, Symbol} = nothing,
    unicode::Union{Nothing, Bool} = nothing,
    theme::Union{Nothing, Theme} = nothing,
    graphics::Union{Nothing, Symbol} = nothing,
)
    return RenderContext(
        region._io;
        display_size = something(display_size, Some(region._display_size)),
        color = something(color, Some(region._color)),
        unicode = something(unicode, Some(region._unicode)),
        interactive = region._interactive,
        theme = something(theme, Some(region._theme)),
        graphics = graphics in (nothing, :kitty, :iterm2) ? :blocks : graphics,
    )
end

"""
    _live__frame(region::LiveRegion) -> Vector{StyledLine}, RenderContext

Render the current frame of the `region`. The display size is read again, and a frame
taller than the terminal is cut with a marker in its last line.
"""
function _live__frame(region::LiveRegion)
    ctx  = _live__context(region)
    view = region._view
    el   = view isa Function ? view() : view
    isnothing(el) && return StyledLine[], ctx

    _live__prepare_measurements!(region._measurements, ctx)

    # One line of the terminal is left for the cursor. The rest is the definite height
    # offered to the content, which matters to elements whose height is `Fill` or
    # `Fraction`.
    limit = max(ctx.display_size[1] - 1, 1)
    lines = _render_lines(element(el), ctx; height = limit)

    if length(lines) > limit
        hidden = length(lines) - limit + 1
        lines  = lines[1:(limit - 1)]
        push!(lines, _styled(_ellipsis(ctx) * " ($hidden more lines)"))
    end

    return lines, ctx
end

"""
    _live__prepare_measurements!(kept::_KeptMeasurements, ctx::RenderContext) -> Nothing

Make the measurements `kept` from the previous frames available in the context `ctx` of a new
frame. They are discarded if the theme or the support of Unicode changed, or if most of them
belong to records that are no longer shown.
"""
function _live__prepare_measurements!(kept::_KeptMeasurements, ctx::RenderContext)
    is_valid = kept.theme === ctx.theme && kept.unicode == ctx.unicode
    is_valid && length(kept.records) <= 2kept.num_used + 100 || empty!(kept.records)

    kept.num_used = 0
    kept.theme    = ctx.theme
    kept.unicode  = ctx.unicode

    ctx._cache[_KEPT_MEASUREMENTS] = kept

    return nothing
end

"""
    _live__rows(region::LiveRegion, columns::Int) -> Int

Return the number of terminal rows that the frame of the `region` occupies in a terminal
with the given number of `columns`. If the terminal became narrower since the frame was
drawn, its lines were wrapped and take more than one row each.
"""
function _live__rows(region::LiveRegion, columns::Int)
    (columns == region._columns || columns <= 0) && return length(region._frame)
    return sum(w -> max(cld(w, columns), 1), region._widths; init = 0)
end

"""
    _live__erase(buf::IO, region::LiveRegion) -> Nothing

Write to `buf` the control sequences that move the cursor to the top of the frame of the
`region` and erase everything from there to the end of the screen.
"""
function _live__erase(buf::IO, region::LiveRegion)
    columns = something(region._display_size, displaysize(region._io))[2]
    rows    = _live__rows(region, columns)

    rows > 0 && print(buf, "\e[", rows, "A")
    print(buf, "\r\e[J")

    return nothing
end

"""
    _live__draw(region::LiveRegion; kwargs...) -> Nothing

Draw the current frame of the `region` over the previous one. The lock of the region must
be held, and the stream must be interactive.

Only the lines that differ from the frame on screen are written, and nothing at all if the
frame did not change. Everything is written again when requested, when permanent output
is inserted, and when the width of the terminal changed, in which case the terminal may
have wrapped the lines on screen.

# Keywords

- `above::Union{Nothing, Vector{UInt8}}`: Output to write permanently where the region is,
    before the frame is drawn below it. It must end with a line break.
    (**Default**: `nothing`)
- `full::Bool`: If `true`, every line is written even if it did not change.
    (**Default**: `false`)
"""
function _live__draw(
    region::LiveRegion; above::Union{Nothing, Vector{UInt8}} = nothing, full::Bool = false
)
    lines, ctx = _live__frame(region)
    columns    = ctx.display_size[2]

    # Each line is kept exactly as it is written, so that frames can be compared.
    frame  = String[]
    widths = Int[]
    line   = IOBuffer()

    for l in lines
        _write_line(line, l, ctx.color)
        push!(frame, String(take!(line)))
        push!(widths, textwidth(l))
    end

    old     = region._frame
    resized = columns != region._columns && !isempty(old)
    full    = full || resized || !isnothing(above)

    if !full && frame == old
        region._last_draw = time()
        return nothing
    end

    # The whole update goes to the stream in one write, so that the frame never appears
    # partially drawn. A line is overwritten and then erased up to its end; hence, the
    # frame does not flicker.
    #
    # NOTE: A line that takes all the columns leaves the cursor on the last column, waiting
    # to wrap. Erasing up to the end of the line in this state deletes the last character
    # in many terminals; hence, such a line is not followed by the erase sequence, which it
    # does not need because nothing of the previous line can be left.
    buf  = IOBuffer()
    rows = _live__rows(region, columns)

    rows > 0 && print(buf, "\e[", rows, "A")
    print(buf, '\r')

    # Wrapped lines and permanent output invalidate everything below the cursor.
    (resized || !isnothing(above)) && print(buf, "\e[J")
    isnothing(above) || write(buf, above)

    for (i, text) in enumerate(frame)
        if !full && i <= length(old) && old[i] == text
            # The line on screen is already right; only move to the next one.
            print(buf, '\n')
        else
            print(buf, text, widths[i] < columns ? "\e[K\n" : "\n")
        end
    end

    # Erase what is left of a taller previous frame.
    print(buf, "\e[J")

    write(region._io, take!(buf))
    flush(region._io)

    empty!(old)
    append!(old, frame)
    empty!(region._widths)
    append!(region._widths, widths)

    region._columns   = columns
    region._last_draw = time()

    return nothing
end

"""
    _live__print_above(region::LiveRegion, output::Vector{UInt8}) -> Nothing

Write `output` permanently above the `region` and redraw the region below it. A line break
is added if `output` does not end with one. On streams without cursor movement the output
is simply written.
"""
function _live__print_above(region::LiveRegion, output::Vector{UInt8})
    isempty(output) && return nothing
    last(output) == UInt8('\n') || push!(output, UInt8('\n'))

    @lock region._lock begin
        if region._active && region._interactive
            _live__draw(region; above = output)
        else
            write(region._io, output)
            flush(region._io)
        end
    end

    return nothing
end

"""
    _live__start_timer!(region::LiveRegion, refresh_rate::Real) -> Nothing

Start the background task that draws the `region` `refresh_rate` times per second. Nothing
happens if it is already running or if the stream is not interactive.
"""
function _live__start_timer!(region::LiveRegion, refresh_rate::Real)
    (region._interactive && isnothing(region._timer)) || return nothing

    period = 1 / refresh_rate

    region._timer = Timer(period; interval = period) do timer
        try
            redraw!(region; force = true)
        catch e
            # A failing view must not keep failing in the background.
            close(timer)
            e isa InterruptException && rethrow(e)
            message = "The background refresh of the live region failed and was stopped."
            @error message exception = (e, catch_backtrace())
        end
    end

    return nothing
end

"""
    mutable struct _OutputCapture

State of the redirection of `stdout` and `stderr` during a live session.

# Fields

- `stdout::Any`: Original `stdout`.
- `stderr::Any`: Original `stderr`.
- `readers::Vector{Any}`: Reading ends of the pipes that replace the streams.
- `tasks::Vector{Task}`: Tasks that move what is read to above the region.
"""
mutable struct _OutputCapture
    stdout::Any
    stderr::Any
    readers::Vector{Any}
    tasks::Vector{Task}
end

"""
    _live__start_capture!(region::LiveRegion) -> Nothing

Redirect `stdout` and `stderr` so that what is written to them appears above the `region`.
"""
function _live__start_capture!(region::LiveRegion)
    original_stdout = stdout
    original_stderr = stderr
    out_reader, _   = redirect_stdout()
    err_reader, _   = redirect_stderr()

    # Output sent with `pretty_terminal` to the redirected streams must be rendered for
    # the region, not captured as plain text.
    @lock _LIVE_REGISTRY_LOCK begin
        _LIVE_REGIONS[_live__key(stdout)] = region
        _LIVE_REGIONS[_live__key(stderr)] = region
    end

    tasks = Task[]

    for reader in (out_reader, err_reader)
        task = @async begin
            while !eof(reader)
                _live__print_above(region, Vector{UInt8}(readline(reader; keep = true)))
            end
        end

        push!(tasks, task)
    end

    region._capture = _OutputCapture(
        original_stdout, original_stderr, Any[out_reader, err_reader], tasks
    )

    return nothing
end

"""
    _live__stop_capture!(region::LiveRegion) -> Nothing

Restore `stdout` and `stderr` if they were redirected by the `region`, after everything
written to them has been moved to above the region.
"""
function _live__stop_capture!(region::LiveRegion)
    capture = region._capture
    capture isa _OutputCapture || return nothing
    region._capture = nothing

    # The writing ends are the current streams. Closing them ends the reading tasks once
    # everything pending has been read.
    out_writer = stdout
    err_writer = stderr

    redirect_stdout(capture.stdout)
    redirect_stderr(capture.stderr)
    close(out_writer)
    close(err_writer)
    foreach(wait, capture.tasks)
    foreach(close, capture.readers)

    return nothing
end

"""
    _live__restore_all() -> Nothing

Show the cursor again on every stream with an active live region. It runs when Julia
exits, so that a session that was never stopped does not leave the cursor hidden.
"""
function _live__restore_all()
    # Almost every session ends without a live region, and this function must not delay the
    # exit.
    isempty(_LIVE_REGIONS) && return nothing

    for region in unique(collect(values(_LIVE_REGIONS)))
        try
            region._interactive && region._active && write(region._io, "\e[?25h")
        catch e
            # The stream may already be closed at exit; there is nothing left to restore.
            e isa Base.IOError || rethrow(e)
        end
    end

    return nothing
end
