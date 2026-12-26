## Description #############################################################################
#
# Logger that shows the records of the standard logging macros as log record elements.
#
############################################################################################

public PrettyLogger, progress_bars

# Level of the progress records of ProgressLogging.jl.
const _PROGRESS_LEVEL = LogLevel(-1)

# Function installed by the extension for ProgressLogging.jl. It receives the arguments of
# `Logging.handle_message` and returns `nothing` if the record is not a progress record, or
# a named tuple with the fields `id`, `parent_id` (`nothing` at the top level), `fraction`
# (`nothing` if unknown), `name`, and `done`.
const _PROGRESS_PARSER = Ref{Any}(nothing)

"""
    struct PrettyLogger <: Logging.AbstractLogger

Logger that turns each record emitted with `@debug`, `@info`, `@warn`, `@error`, or
`@logmsg` into a [`LogRecord`](@ref) element. Code that logs, including other packages,
needs no change.

    PrettyLogger([io::IO]; kwargs...) -> PrettyLogger

Create a logger that prints to `io`, which defaults to `stdout`. While a live region is
active on the same stream, the records are printed above it and remain in the scrollback.

The standard conventions are honored: `maxlog` limits how many times a record is shown,
and `exception = (error, backtrace)` is shown as an error block.

When **ProgressLogging.jl** is loaded, the progress records it defines (`@withprogress`,
`@logprogress`) drive [`ProgressBar`](@ref)s instead of being printed. These bars are
shown by themselves when there is no live region; otherwise they are available from
[`progress_bars`](@ref) to be placed in the view.

# Keywords

- `min_level::LogLevel`: Records below this level are discarded.
    (**Default**: `Logging.Info`)
- `format::LogFormat`: Shapes of the records.
    (**Default**: `LogFormat()`)
- `style::LogStyle`: Faces of the records.
    (**Default**: `LogStyle()`)
- `time_source::Union{Nothing, Function}`: Function without arguments that returns the
    time of a record, for example the current simulation time. `nothing` uses the wall
    clock. A record can override it with the reserved key `_time`, as in
    `@info "Event" _time = t`.
    (**Default**: `nothing`)
- `buffer::Union{Nothing, LogBuffer}`: If given, the records are stored in this buffer
    instead of printed, to be shown by a [`LogView`](@ref).
    (**Default**: `nothing`)
- `display_size`, `color`, `unicode`, `theme`: Same as in [`pretty_terminal`](@ref).

# Extended help

## Examples

```julia
using Logging

with_logger(PrettyLogger(; min_level = Logging.Debug, time_source = () -> sim.t)) do
    @info "Propagation started" orbit = :sso step = 0.5
    @warn "Eclipse entry" _time = 1432.0
end
```
"""
struct PrettyLogger <: Logging.AbstractLogger
    io::IO
    min_level::LogLevel
    format::LogFormat
    style::LogStyle
    time_source::Union{Nothing, Function}
    buffer::Union{Nothing, LogBuffer}

    # == Private Fields ====================================================================

    # Keywords passed to `pretty_terminal`.
    _options::@NamedTuple{
        display_size::Union{Nothing, Tuple{Int, Int}},
        color::Union{Nothing, Bool, Symbol},
        unicode::Union{Nothing, Bool},
        theme::Union{Nothing, Theme},
    }

    # Number of times that each record limited by `maxlog` can still be shown.
    _limits::Dict{Any, Int}

    # Progress bars driven by progress records, by identifier, with their nesting depth.
    _bars::Dict{Any, Tuple{ProgressBar, Int}}

    # Order in which the progress bars were created.
    _bar_order::Vector{Any}

    # Lock that protects the mutable fields.
    _lock::ReentrantLock
end

function PrettyLogger(
    @nospecialize(io::IO = stdout);
    min_level::LogLevel = Logging.Info,
    format::LogFormat = LogFormat(),
    style::LogStyle = LogStyle(),
    time_source::Union{Nothing, Function} = nothing,
    buffer::Union{Nothing, LogBuffer} = nothing,
    display_size::Union{Nothing, Tuple{Integer, Integer}} = nothing,
    color::Union{Nothing, Bool, Symbol} = nothing,
    unicode::Union{Nothing, Bool} = nothing,
    theme::Union{Nothing, Theme} = nothing,
)
    size = isnothing(display_size) ? nothing : (Int(display_size[1]), Int(display_size[2]))

    return PrettyLogger(
        io,
        min_level,
        format,
        style,
        time_source,
        buffer,
        (; display_size = size, color, unicode, theme),
        Dict{Any, Int}(),
        Dict{Any, Tuple{ProgressBar, Int}}(),
        Any[],
        ReentrantLock(),
    )
end

function Base.show(io::IO, logger::PrettyLogger)
    print(io, "PrettyLogger(min_level = ", logger.min_level, ")")
    return nothing
end

"""
    progress_bars(logger::PrettyLogger) -> Vector{ProgressBar}

Return the progress bars that the `logger` is currently driving from the progress records
of **ProgressLogging.jl**, in the order in which they were created. Use it to place these
bars in the view of a live region.

# Extended help

## Examples

```julia
set_view!(region) do
    VStack(status_panel(sim), progress_bars(logger)...)
end
```
"""
function progress_bars(logger::PrettyLogger)
    return @lock logger._lock ProgressBar[
        first(logger._bars[id]) for id in logger._bar_order
    ]
end

# The level of the progress records is always let through, so that they reach the logger
# even though they are below the information level.
function Logging.min_enabled_level(logger::PrettyLogger)
    return min(logger.min_level, _PROGRESS_LEVEL)
end

function Logging.shouldlog(logger::PrettyLogger, level, _module, group, id)
    return level >= logger.min_level || level == _PROGRESS_LEVEL
end

Logging.catch_exceptions(::PrettyLogger) = false

function Logging.handle_message(
    logger::PrettyLogger,
    level::LogLevel,
    message,
    _module,
    group,
    id,
    file,
    line;
    kwargs...,
)
    # Progress records drive bars instead of being printed.
    parser = _PROGRESS_PARSER[]

    if !isnothing(parser)
        parsed = parser(level, message, _module, group, id, file, line; kwargs...)

        if !isnothing(parsed)
            _logger__handle_progress(logger, parsed)
            return nothing
        end
    end

    level >= logger.min_level || return nothing

    # Honor the `maxlog` convention.
    maxlog = get(kwargs, :maxlog, nothing)

    if maxlog isa Integer
        remaining = @lock logger._lock begin
            left = get!(logger._limits, id, Int(maxlog))
            logger._limits[id] = left - 1
            left
        end

        remaining > 0 || return nothing
    end

    record = _logger__record(logger, level, message, _module, file, line, kwargs)

    if isnothing(logger.buffer)
        pretty_terminal(logger.io, record; logger._options...)
    else
        push!(logger.buffer, record)

        # The buffer is shown by a view; hence, a draw is requested.
        region = _live__active_region(logger.io)
        isnothing(region) || redraw!(region)
    end

    return nothing
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _logger__record(logger::PrettyLogger, level::LogLevel, message, _module, file, line, kwargs) -> LogRecord

Build the element for a record received by the `logger`. The reserved keys `_time`,
`maxlog`, and `exception` are removed from the key-value pairs `kwargs` and interpreted.
"""
function _logger__record(
    logger::PrettyLogger, level::LogLevel, message, _module, file, line, kwargs
)
    time  = nothing
    pairs = Pair{String, Any}[]

    for (k, v) in kwargs
        if k === :_time
            time = v
        elseif k === :maxlog
            continue
        elseif k === :exception
            push!(pairs, "exception" => _logger__exception_text(v))
        else
            push!(pairs, string(k) => v)
        end
    end

    if isnothing(time)
        time = isnothing(logger.time_source) ? Dates.now() : logger.time_source()
    end

    source = string(
        isnothing(_module) ? "" : string(_module, " "),
        isnothing(file) ? "" : basename(string(file)),
        isnothing(line) ? "" : string(":", line),
    )

    text =
        message isa AbstractString ? message :
        sprint(print, message; context = :compact => true)

    return LogRecord(
        level,
        text,
        pairs;
        time,
        source = isempty(source) ? nothing : source,
        format = logger.format,
        style = logger.style,
    )
end

"""
    _logger__exception_text(exception) -> String

Return the text shown for the value of the `exception` key of a record, which by
convention is an exception or a tuple with an exception and its backtrace.
"""
function _logger__exception_text(@nospecialize(exception))
    if exception isa Tuple && length(exception) == 2 && first(exception) isa Exception
        return sprint(showerror, exception[1], exception[2])
    end

    exception isa Exception && return sprint(showerror, exception)

    return sprint(print, exception)
end

"""
    _logger__handle_progress(logger::PrettyLogger, parsed::NamedTuple) -> Nothing

Create, advance, or finish the progress bar of the `logger` that corresponds to the
`parsed` progress record. Bars of nested progress are indented under their parents.
"""
function _logger__handle_progress(logger::PrettyLogger, parsed::NamedTuple)
    bar = @lock logger._lock begin
        entry = get(logger._bars, parsed.id, nothing)

        if isnothing(entry)
            # A record that only closes an unknown progress has nothing to show.
            parsed.done && return nothing

            parent = get(logger._bars, parsed.parent_id, nothing)
            depth  = isnothing(parent) ? 0 : last(parent) + 1

            bar = ProgressBar(;
                total = 1.0, description = _spaces(2 * depth) * parsed.name, io = logger.io
            )

            entry = (bar, depth)

            logger._bars[parsed.id] = entry
            push!(logger._bar_order, parsed.id)
        end

        if parsed.done
            delete!(logger._bars, parsed.id)
            filter!(!=(parsed.id), logger._bar_order)
        end

        first(entry)
    end

    if parsed.done
        # The record that closes a progress carries no fraction; the bar ends complete.
        update!(bar, something(bar.total, bar._count))
        finish!(bar)
    else
        update!(bar, something(parsed.fraction, bar._count))
    end

    return nothing
end
