## Description #############################################################################
#
# Progress reporting: the mutable states (`ProgressBar`, `Spinner`) and the immutable
# element that shows a snapshot of them (`ProgressLine`).
#
############################################################################################

public ProgressBar, Spinner, ProgressLine, ProgressFormat, ProgressStyle
public progress, next!, finish!, start!, progress_format__ascii

# Valid columns of a progress line.
const _PROGRESS_COLUMNS = (
    :spinner, :description, :bar, :percentage, :count, :elapsed, :eta
)

############################################################################################
#                                     Format and Style                                     #
############################################################################################

"""
    struct ProgressFormat

Shapes of a [`ProgressLine`](@ref), and therefore of [`ProgressBar`](@ref) and
[`Spinner`](@ref). Unset fields are taken from the theme.

    ProgressFormat(; kwargs...) -> ProgressFormat

# Keywords

- `columns::Union{Nothing, Vector{Symbol}}`: Columns to show, in order: `:spinner`,
    `:description`, `:bar`, `:percentage`, `:count`, `:elapsed`, and `:eta`. Columns that
    need the total are omitted when the total is unknown.
    (**Default**: `nothing`)
- `filled::Union{Nothing, String}`: Text that fills one cell of the completed part of the
    bar.
    (**Default**: `nothing`)
- `track::Union{Nothing, String}`: Text that fills one cell of the remaining part of the
    bar.
    (**Default**: `nothing`)
- `track_start::Union{Nothing, String}`: Text of the first cell of the remaining part of
    the bar.
    (**Default**: `nothing`)
- `spinner_frames::Union{Nothing, Vector{String}}`: Frames of the spinner animation, which
    must have the same display width.
    (**Default**: `nothing`)
- `spinner_interval::Union{Nothing, Float64}`: Time during which each frame of the spinner
    is shown, in seconds.
    (**Default**: `nothing`)
- `done_mark::Union{Nothing, String}`: Text that replaces the spinner when the work is
    finished.
    (**Default**: `nothing`)
"""
struct ProgressFormat
    columns::Union{Nothing, Vector{Symbol}}
    filled::Union{Nothing, String}
    track::Union{Nothing, String}
    track_start::Union{Nothing, String}
    spinner_frames::Union{Nothing, Vector{String}}
    spinner_interval::Union{Nothing, Float64}
    done_mark::Union{Nothing, String}

    # == Constructors ======================================================================

    function ProgressFormat(
        columns, filled, track, track_start, spinner_frames, spinner_interval, done_mark
    )
        if !isnothing(columns)
            for c in columns
                _check_symbol(:columns, c, _PROGRESS_COLUMNS)
            end
        end

        !isnothing(spinner_frames) &&
            isempty(spinner_frames) &&
            throw(ArgumentError("The spinner must have at least one frame."))

        !isnothing(spinner_interval) &&
            spinner_interval <= 0 &&
            throw(ArgumentError("The spinner interval must be greater than 0."))

        return new(
            isnothing(columns) ? nothing : collect(Symbol, columns),
            isnothing(filled) ? nothing : String(filled),
            isnothing(track) ? nothing : String(track),
            isnothing(track_start) ? nothing : String(track_start),
            isnothing(spinner_frames) ? nothing : collect(String, spinner_frames),
            isnothing(spinner_interval) ? nothing : Float64(spinner_interval),
            isnothing(done_mark) ? nothing : String(done_mark),
        )
    end
end

function ProgressFormat(;
    columns = nothing,
    filled = nothing,
    track = nothing,
    track_start = nothing,
    spinner_frames = nothing,
    spinner_interval = nothing,
    done_mark = nothing,
)
    return ProgressFormat(
        columns, filled, track, track_start, spinner_frames, spinner_interval, done_mark
    )
end

function Base.:(==)(a::ProgressFormat, b::ProgressFormat)
    return all(i -> getfield(a, i) == getfield(b, i), 1:fieldcount(ProgressFormat))
end

"""
    struct ProgressStyle

Faces of a [`ProgressLine`](@ref). Unset fields are taken from the theme.

    ProgressStyle(; kwargs...) -> ProgressStyle

# Keywords

- `filled::Union{Nothing, Face}`: Face of the completed part of the bar.
    (**Default**: `nothing`)
- `track::Union{Nothing, Face}`: Face of the remaining part of the bar.
    (**Default**: `nothing`)
- `spinner::Union{Nothing, Face}`: Face of the spinner.
    (**Default**: `nothing`)
- `description::Union{Nothing, Face}`: Face of the description.
    (**Default**: `nothing`)
- `percentage::Union{Nothing, Face}`: Face of the percentage and of the count.
    (**Default**: `nothing`)
- `time::Union{Nothing, Face}`: Face of the elapsed and remaining times.
    (**Default**: `nothing`)
"""
@kwdef struct ProgressStyle
    filled::Union{Nothing, Face}      = nothing
    track::Union{Nothing, Face}       = nothing
    spinner::Union{Nothing, Face}     = nothing
    description::Union{Nothing, Face} = nothing
    percentage::Union{Nothing, Face}  = nothing
    time::Union{Nothing, Face}        = nothing
end

"Progress format that uses only ASCII characters."
const progress_format__ascii = ProgressFormat(;
    filled         = "#",
    track          = "-",
    track_start    = "-",
    spinner_frames = ["|", "/", "-", "\\"],
    done_mark      = "*",
)

function default_element_theme(::Type{ProgressFormat})
    return ProgressFormat(;
        columns          = [:spinner, :description, :bar, :percentage, :elapsed, :eta],
        filled           = "━",
        track            = "━",
        track_start      = "╺",
        spinner_frames   = ["⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"],
        spinner_interval = 0.1,
        done_mark        = "✔",
    )
end

function default_element_theme(::Type{ProgressStyle})
    return ProgressStyle(;
        filled     = _face(; foreground = :green),
        track      = _face(; foreground = :bright_black),
        spinner    = _face(; foreground = :green),
        percentage = _face(; weight = :bold),
        time       = _face(; foreground = :bright_black),
    )
end

ascii_element_theme(::Type{ProgressFormat}) = progress_format__ascii

############################################################################################
#                                         Element                                          #
############################################################################################

"""
    struct ProgressLine <: AbstractElement

Immutable element that shows the progress of some work in one line: spinner, description,
bar, percentage, count, and times. It is what a [`ProgressBar`](@ref) or a
[`Spinner`](@ref) becomes for each frame, and it can also be used on its own.

    ProgressLine(; kwargs...) -> ProgressLine

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | Named tuple with the values to show.                           |
| `layout`  | Width `Fill(1)`; overflow `:crop`.                             |
| `format`  | [`ProgressFormat`](@ref).                                      |
| `style`   | [`ProgressStyle`](@ref).                                       |

# Keywords

- `description::AbstractString`: Text that identifies the work.
    (**Default**: `""`)
- `count::Real`: Amount of work done.
    (**Default**: 0)
- `total::Union{Nothing, Real}`: Amount of work to do, or `nothing` if it is unknown, in
    which case the bar, the percentage, and the remaining time are not shown.
    (**Default**: `nothing`)
- `elapsed::Real`: Time since the work started, in seconds.
    (**Default**: 0)
- `done::Bool`: Whether the work is finished.
    (**Default**: `false`)
- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, ProgressFormat}`: Shapes. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::ProgressStyle`: Faces.
    (**Default**: `ProgressStyle()`)
- Any field of [`Layout`](@ref) or [`ProgressFormat`](@ref) can be passed as a flat
    keyword.

# Extended help

## Examples

```julia
ProgressLine(; description = "Propagating", count = 58, total = 100, elapsed = 12)
```
"""
struct ProgressLine <: AbstractElement
    content::@NamedTuple{
        description::StyledLine,
        count::Float64,
        total::Union{Nothing, Float64},
        elapsed::Float64,
        done::Bool,
        counter::String,
    }
    layout::Layout
    format::ProgressFormat
    style::ProgressStyle
end

function ProgressLine(;
    description::AbstractString = "",
    count::Real = 0,
    total::Union{Nothing, Real} = nothing,
    elapsed::Real = 0,
    done::Bool = false,
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, ProgressFormat} = nothing,
    style::ProgressStyle = ProgressStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(ProgressFormat, layout, format, kwargs)

    # The counter keeps the way the caller wrote the numbers, e.g. integers.
    show_number = x -> sprint(print, x; context = :compact => true)
    counter     = show_number(count)
    isnothing(total) || (counter *= "/" * show_number(total))

    content = (;
        description = first(_split_lines(description)),
        count = Float64(count),
        total = isnothing(total) ? nothing : Float64(total),
        elapsed = max(Float64(elapsed), 0.0),
        done,
        counter,
    )

    return ProgressLine(content, lowered_layout, lowered_format, style)
end

default_width(::ProgressLine) = Fill(1)

function measure_content(el::ProgressLine, ctx::RenderContext)
    return measure(_progress__row(el, ctx), ctx)
end

function render_content(
    el::ProgressLine, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    return render(_progress__row(el, ctx), ctx, width; exact = true)
end

############################################################################################
#                                          States                                          #
############################################################################################

"""
    mutable struct ProgressBar

Mutable state of a progress bar. It is advanced with [`next!`](@ref) or
[`update!`](@ref) and ended with [`finish!`](@ref).

    ProgressBar(; kwargs...) -> ProgressBar

Creating a bar draws nothing. A bar is shown in one of two ways:

- Placed in the view of a live region, where it is converted to a
  [`ProgressLine`](@ref) for each frame: `set_view!(() -> VStack(status, bar), region)`.
- By itself: if there is no live region on its stream when it starts, which happens at the
  first [`next!`](@ref) or with [`start!`](@ref), the package shows it in a region of its
  own. Bars shown this way are stacked, and each one is removed when it finishes.

# Keywords

- `total::Union{Nothing, Real}`: Amount of work to do, or `nothing` if it is unknown.
    (**Default**: `nothing`)
- `description::AbstractString`: Text that identifies the work.
    (**Default**: `""`)
- `io::IO`: Stream on which the bar is shown.
    (**Default**: `stdout`)
- `transient::Bool`: If `true`, a bar shown by itself leaves nothing on screen when it
    finishes; otherwise its final state is printed permanently.
    (**Default**: `false`)
- `format::ProgressFormat`: Shapes.
    (**Default**: `ProgressFormat()`)
- `style::ProgressStyle`: Faces.
    (**Default**: `ProgressStyle()`)

# Extended help

## Examples

```julia
bar = ProgressBar(; total = 100, description = "Propagating")

for k in 1:100
    next!(bar)
end

finish!(bar)
```
"""
mutable struct ProgressBar
    const total::Union{Nothing, Float64}
    description::String
    const io::IO
    const transient::Bool
    const format::ProgressFormat
    const style::ProgressStyle

    # == Private Fields ====================================================================

    # Amount of work done.
    _count::Float64

    # Whether the amounts are integers, which affects only how the counter is written.
    const _integer::Bool

    # Time at which the work started and ended, as returned by `time()`, or `nothing`.
    _start_time::Union{Nothing, Float64}
    _end_time::Union{Nothing, Float64}

    # Automatic region in which the bar is shown, if any.
    _region::Union{Nothing, LiveRegion}
end

function ProgressBar(;
    total::Union{Nothing, Real} = nothing,
    description::AbstractString = "",
    io::IO = stdout,
    transient::Bool = false,
    format::ProgressFormat = ProgressFormat(),
    style::ProgressStyle = ProgressStyle(),
)
    !isnothing(total) && total < 0 && throw(ArgumentError("`total` must not be negative."))

    return ProgressBar(
        isnothing(total) ? nothing : Float64(total),
        String(description),
        io,
        transient,
        format,
        style,
        0.0,
        isnothing(total) || total isa Integer,
        nothing,
        nothing,
        nothing,
    )
end

function Base.show(io::IO, bar::ProgressBar)
    print(io, "ProgressBar(", repr(bar.description), ", ", _progress__counter(bar), ")")
    return nothing
end

"""
    mutable struct Spinner

Mutable state of a spinner, for work of unknown length. It is a [`ProgressBar`](@ref)
without total whose animation depends only on the elapsed time.

    Spinner(; kwargs...) -> Spinner

Creating a spinner draws nothing. Like a bar, it is shown either placed in the view of a
live region or by itself after [`start!`](@ref). A spinner shown by itself turns on the
background refresh of its region, so that it animates while the calling code is waiting.

# Keywords

- `description::AbstractString`: Text that identifies the work.
    (**Default**: `""`)
- `io::IO`: Stream on which the spinner is shown.
    (**Default**: `stdout`)
- `transient::Bool`: If `true`, a spinner shown by itself leaves nothing on screen when it
    finishes; otherwise its final state is printed permanently.
    (**Default**: `false`)
- `format::ProgressFormat`: Shapes.
    (**Default**: `ProgressFormat()`)
- `style::ProgressStyle`: Faces.
    (**Default**: `ProgressStyle()`)

# Extended help

## Examples

```julia
spinner = start!(Spinner(; description = "Loading ephemeris"))
load_ephemeris()
finish!(spinner)
```
"""
struct Spinner
    # == Private Fields ====================================================================

    _bar::ProgressBar
end

function Spinner(;
    description::AbstractString = "",
    io::IO = stdout,
    transient::Bool = false,
    format::ProgressFormat = ProgressFormat(),
    style::ProgressStyle = ProgressStyle(),
)
    return Spinner(ProgressBar(; description, io, transient, format, style))
end

function Base.show(io::IO, spinner::Spinner)
    print(io, "Spinner(", repr(spinner._bar.description), ")")
    return nothing
end

"""
    element(state::Union{ProgressBar, Spinner}) -> ProgressLine

Return an immutable snapshot of the `state` as it is now. This conversion is what allows a
bar or a spinner to be placed directly in the view of a live region.
"""
function element(bar::ProgressBar)
    return ProgressLine(;
        description = bar.description,
        count = bar._integer ? round(Int, bar._count) : bar._count,
        total = if isnothing(bar.total)
            nothing
        elseif bar._integer
            round(Int, bar.total)
        else
            bar.total
        end,
        elapsed = _progress__elapsed(bar),
        done = !isnothing(bar._end_time),
        format = bar.format,
        style = bar.style,
    )
end

element(spinner::Spinner) = element(spinner._bar)

"""
    start!(state::Union{ProgressBar, Spinner}) -> Union{ProgressBar, Spinner}

Start the clock of the `state` and return it. If there is no live region on its stream, it
is shown in a region owned by the package. Calling it again has no effect.
"""
function start!(bar::ProgressBar)
    isnothing(bar._start_time) || return bar
    bar._start_time = time()
    _progress__attach!(bar, false)
    return bar
end

function start!(spinner::Spinner)
    isnothing(spinner._bar._start_time) || return spinner
    spinner._bar._start_time = time()
    _progress__attach!(spinner._bar, true)
    return spinner
end

"""
    next!(bar::ProgressBar, step::Real = 1; kwargs...) -> Nothing

Advance the `bar` by `step`, starting it if necessary, and request a draw of the live
region on its stream. The call is cheap when repeated very often.

# Keywords

- `description::Union{Nothing, AbstractString}`: New description, or `nothing` to keep the
    current one.
    (**Default**: `nothing`)
"""
function next!(
    bar::ProgressBar, step::Real = 1; description::Union{Nothing, AbstractString} = nothing
)
    return update!(bar, bar._count + step; description)
end

"""
    update!(bar::ProgressBar, count::Real; kwargs...) -> Nothing

Set the amount of work done of the `bar` to `count`, starting it if necessary, and request
a draw of the live region on its stream.

# Keywords

- `description::Union{Nothing, AbstractString}`: New description, or `nothing` to keep the
    current one.
    (**Default**: `nothing`)
"""
function update!(
    bar::ProgressBar, count::Real; description::Union{Nothing, AbstractString} = nothing
)
    start!(bar)
    bar._count = Float64(count)
    isnothing(description) || (bar.description = String(description))
    _progress__notify(bar)

    return nothing
end

"""
    finish!(state::Union{ProgressBar, Spinner}) -> Nothing

Mark the work of the `state` as finished and stop its clock. A state shown by itself is
removed from the screen, after its final line is printed permanently unless it is
transient. Calling it again has no effect.
"""
function finish!(bar::ProgressBar)
    isnothing(bar._end_time) || return nothing
    start!(bar)
    bar._end_time = time()

    region = bar._region

    if isnothing(region)
        # The bar is placed in a view of the user, which decides what to do with it.
        _progress__notify(bar; force = true)
        return nothing
    end

    _progress__detach!(bar, region)

    return nothing
end

finish!(spinner::Spinner) = finish!(spinner._bar)

"""
    progress(itr; kwargs...) -> ProgressIterator

Wrap the iterable `itr` so that iterating over it advances a [`ProgressBar`](@ref), which
is started at the first iteration and finished at the last. The keywords are those of
`ProgressBar`; the total defaults to the length of `itr` when it is known.

The bar is the field `bar` of the returned object, so that it can be placed in the view of
a live region.

If the loop ends early, e.g. with `break` or an error, the bar is not finished and stays on
screen. Call [`stop!`](@ref) without arguments to remove it.

# Keywords

- `bar::Union{Nothing, ProgressBar}`: Existing bar to advance instead of creating one. It
    cannot be combined with the other keywords.
    (**Default**: `nothing`)

# Extended help

## Examples

```julia
for k in progress(1:1000; description = "Propagating")
    step!(sim)
end
```
"""
function progress(@nospecialize(itr); bar::Union{Nothing, ProgressBar} = nothing, kwargs...)
    if !isnothing(bar)
        isempty(kwargs) ||
            throw(ArgumentError("`bar` cannot be combined with other keywords."))
        return ProgressIterator(itr, bar)
    end

    total =
        Base.IteratorSize(itr) isa Union{Base.HasLength, Base.HasShape} ? length(itr) :
        nothing

    return ProgressIterator(itr, ProgressBar(; total, kwargs...))
end

"""
    struct ProgressIterator

Iterable returned by [`progress`](@ref).

# Fields

- `itr::Any`: Wrapped iterable.
- `bar::ProgressBar`: Bar that is advanced by the iteration.
"""
struct ProgressIterator
    itr::Any
    bar::ProgressBar
end

Base.IteratorSize(::Type{ProgressIterator}) = Base.SizeUnknown()
Base.IteratorEltype(::Type{ProgressIterator}) = Base.EltypeUnknown()

function Base.iterate(p::ProgressIterator)
    start!(p.bar)
    next = iterate(p.itr)
    isnothing(next) && finish!(p.bar)
    return next
end

function Base.iterate(p::ProgressIterator, state)
    # Reaching this point means that the body of the loop ran once more.
    next!(p.bar)
    next = iterate(p.itr, state)
    isnothing(next) && finish!(p.bar)
    return next
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _progress__elapsed(bar::ProgressBar) -> Float64

Return the time, in seconds, during which the `bar` has been running.
"""
function _progress__elapsed(bar::ProgressBar)
    start = bar._start_time
    isnothing(start) && return 0.0
    return something(bar._end_time, time()) - start
end

"""
    _progress__counter(bar::ProgressBar) -> String

Return the amount of work done of the `bar`, followed by the total if it is known.
"""
_progress__counter(bar::ProgressBar) = element(bar).content.counter

"""
    _progress__format_time(seconds::Real) -> String

Return `seconds` formatted as `MM:SS`, or `H:MM:SS` from one hour on.
"""
function _progress__format_time(seconds::Real)
    total   = isfinite(seconds) ? round(Int, max(seconds, 0)) : 0
    h, rest = divrem(total, 3600)
    m, s    = divrem(rest, 60)

    h > 0 && return string(h, ":", lpad(m, 2, '0'), ":", lpad(s, 2, '0'))

    return string(lpad(m, 2, '0'), ":", lpad(s, 2, '0'))
end

"""
    _progress__row(el::ProgressLine, ctx::RenderContext) -> HStack

Return the row of elements that draws the progress line `el` with the format and style
resolved for the context `ctx`.
"""
function _progress__row(el::ProgressLine, ctx::RenderContext)
    fmt   = themed_format(el, ctx)
    sty   = themed_style(el, ctx)
    c     = el.content
    ratio = if isnothing(c.total)
        nothing
    elseif c.total > 0
        clamp(c.count / c.total, 0.0, 1.0)
    else
        1.0
    end
    cells = AbstractElement[]

    # Cells with a fixed width are never wrapped; hence, the line always has one line. When
    # space is missing, the description is shortened first and then the line is cut.
    cell =
        (text, face) -> TextBlock(
            _apply_face(text, face); width = Fixed(textwidth(text)), overflow = :crop
        )

    for column in fmt.columns
        if column === :spinner
            frames = fmt.spinner_frames
            index  = floor(Int, c.elapsed / fmt.spinner_interval) % length(frames) + 1
            push!(cells, cell(c.done ? fmt.done_mark : frames[index], sty.spinner))
        elseif column === :description
            isempty(c.description) && continue
            text = _apply_face(c.description, sty.description)
            push!(cells, TextBlock(text; overflow = :ellipsis))
        elseif column === :bar
            isnothing(ratio) && continue
            push!(
                cells,
                Gauge(
                    ratio;
                    format = GaugeFormat(;
                        filled = fmt.filled,
                        track = fmt.track,
                        track_start = fmt.track_start,
                        show_percentage = false,
                    ),
                    style = GaugeStyle(; filled = sty.filled, track = sty.track),
                    min_width = 4,
                ),
            )
        elseif column === :percentage
            isnothing(ratio) && continue

            # The small offset keeps exact ratios, such as 58/100, from being rounded down
            # by the floating-point representation.
            push!(
                cells, cell(lpad(floor(Int, 100 * ratio + 1e-9), 3) * "%", sty.percentage)
            )
        elseif column === :count
            push!(cells, cell(c.counter, sty.percentage))
        elseif column === :elapsed
            push!(cells, cell(_progress__format_time(c.elapsed), sty.time))
        elseif column === :eta
            (isnothing(ratio) || c.done) && continue
            eta =
                ratio > 0 ? _progress__format_time(c.elapsed * (1 - ratio) / ratio) :
                "--:--"
            push!(cells, cell("ETA " * eta, sty.time))
        end
    end

    return HStack(cells...; gap = 1, overflow = :ellipsis)
end

"""
    _progress__notify(bar::ProgressBar; force::Bool = false) -> Nothing

Request a draw of the live region on the stream of the `bar`, if there is one. If `force`
is `true`, the minimum interval between draws is ignored.
"""
function _progress__notify(bar::ProgressBar; force::Bool = false)
    region = something(bar._region, Some(_live__active_region(bar.io)))
    isnothing(region) || redraw!(region; force)
    return nothing
end

"""
    _progress__attach!(bar::ProgressBar, animated::Bool) -> Nothing

Make sure that the `bar` can be seen. If there is no live region on its stream, a region
owned by the package is started; if the region there is owned by the package, the bar is
added to it. A region of the user is left alone, because its view decides what is shown.
If `animated` is `true`, the background refresh of a region owned by the package is turned
on.
"""
function _progress__attach!(bar::ProgressBar, animated::Bool)
    region = @lock _LIVE_REGISTRY_LOCK begin
        current = _live__active_region(bar.io)

        if isnothing(current)
            current = _live__start(
                bar.io,
                nothing;
                transient = true,
                min_interval = 0.1,
                auto_refresh = false,
                refresh_rate = 10,
                capture_output = false,
                interactive = nothing,
                display_size = nothing,
                color = nothing,
                unicode = nothing,
                theme = nothing,
                automatic = true,
            )

            # The view stacks a snapshot of every state attached to the region.
            states = current._states
            current._view = () -> VStack(states...)
        end

        current
    end

    region._automatic || return nothing

    @lock region._lock begin
        push!(region._states, bar)
        bar._region = region
    end

    animated && _live__start_timer!(region, 10)
    redraw!(region; force = true)

    return nothing
end

"""
    _progress__detach!(bar::ProgressBar, region::LiveRegion) -> Nothing

Remove the finished `bar` from the `region` owned by the package. Its final line is printed
permanently unless the bar is transient, and the region is stopped when no state is left.
"""
function _progress__detach!(bar::ProgressBar, region::LiveRegion)
    remaining = @lock region._lock begin
        filter!(s -> s !== bar, region._states)
        bar._region = nothing
        length(region._states)
    end

    if !bar.transient
        # The final line is rendered for the stream of the region and stays on screen.
        buf = IOBuffer()
        ctx = RenderContext(
            region._io;
            display_size = region._display_size,
            color = region._color,
            unicode = region._unicode,
            theme = region._theme,
        )

        # The line is stacked as in the view of the region; hence, it keeps the natural
        # width that it had while the bar was running instead of filling the terminal.
        _print_element(buf, VStack(bar), ctx; trailing_newline = true)
        _live__print_above(region, take!(buf))
    end

    if remaining == 0
        stop!(region)
    else
        redraw!(region; force = true)
    end

    return nothing
end
