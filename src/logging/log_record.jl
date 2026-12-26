## Description #############################################################################
#
# Log record element.
#
############################################################################################

public LogRecord, LogFormat, LogStyle
public log_format__tree, log_format__inline, log_format__columns, log_format__ascii

# Valid arrangements of a log record.
const _LOG_ARRANGEMENTS = (:tree, :inline, :columns)

# Width of the column that holds the level label.
const _LOG_LEVEL_WIDTH = 7

# Width of the column that holds the source in the `:columns` arrangement.
const _LOG_SOURCE_WIDTH = 24

"""
    struct LogFormat

Shapes of a [`LogRecord`](@ref). Unset fields are taken from the theme.

    LogFormat(; kwargs...) -> LogFormat

# Keywords

- `arrangement::Union{Nothing, Symbol}`: How the parts of a record are arranged. `:tree`
    puts each key-value pair on its own line under the message, joined by guide lines;
    `:inline` puts the pairs after the message as `(key: value, …)`, with a hanging indent
    when wrapped; `:columns` uses fixed columns for time, level, source, and message.
    (**Default**: `nothing`)
- `show_time::Union{Nothing, Bool}`: Whether the time is shown.
    (**Default**: `nothing`)
- `show_level::Union{Nothing, Bool}`: Whether the level is shown.
    (**Default**: `nothing`)
- `show_source::Union{Nothing, Bool}`: Whether the source (module, file, and line) is
    shown.
    (**Default**: `nothing`)
- `time_format::Union{Nothing, String}`: Format of the times given as dates, in the syntax
    of `Dates.format`.
    (**Default**: `nothing`)
- `time_unit::Union{Nothing, String}`: Text appended, after a space, to the times given as
    numbers, such as a simulation time. An empty string appends nothing.
    (**Default**: `nothing`)
- `level_labels::Union{Nothing, Vector{Pair{LogLevel, String}}}`: Labels of the levels.
    Levels that are not listed use the standard labels, or their text representation if
    they are not standard.
    (**Default**: `nothing`)
- `guides::Union{Nothing, Symbol}`: Guide characters of the `:tree` arrangement:
    `:single`, `:rounded`, `:thick`, `:double`, or `:ascii`.
    (**Default**: `nothing`)
"""
struct LogFormat
    arrangement::Union{Nothing, Symbol}
    show_time::Union{Nothing, Bool}
    show_level::Union{Nothing, Bool}
    show_source::Union{Nothing, Bool}
    time_format::Union{Nothing, String}
    time_unit::Union{Nothing, String}
    level_labels::Union{Nothing, Vector{Pair{LogLevel, String}}}
    guides::Union{Nothing, Symbol}

    # == Constructors ======================================================================

    function LogFormat(
        arrangement,
        show_time,
        show_level,
        show_source,
        time_format,
        time_unit,
        level_labels,
        guides,
    )
        _check_symbol(:arrangement, arrangement, _LOG_ARRANGEMENTS)
        _check_symbol(:guides, guides, keys(_TREE_GUIDES))

        labels = if isnothing(level_labels)
            nothing
        else
            Pair{LogLevel, String}[
                convert(LogLevel, first(p)) => String(last(p)) for p in level_labels
            ]
        end

        return new(
            arrangement,
            show_time,
            show_level,
            show_source,
            isnothing(time_format) ? nothing : String(time_format),
            isnothing(time_unit) ? nothing : String(time_unit),
            labels,
            guides,
        )
    end
end

function LogFormat(;
    arrangement = nothing,
    show_time = nothing,
    show_level = nothing,
    show_source = nothing,
    time_format = nothing,
    time_unit = nothing,
    level_labels = nothing,
    guides = nothing,
)
    return LogFormat(
        arrangement,
        show_time,
        show_level,
        show_source,
        time_format,
        time_unit,
        level_labels,
        guides,
    )
end

function Base.:(==)(a::LogFormat, b::LogFormat)
    return all(i -> getfield(a, i) == getfield(b, i), 1:fieldcount(LogFormat))
end

"""
    struct LogStyle

Faces of a [`LogRecord`](@ref). Unset fields are taken from the theme.

    LogStyle(; kwargs...) -> LogStyle

The face of a level that is not standard is that of the closest standard level below it.

# Keywords

- `debug::Union{Nothing, Face}`: Face of the label of the debug level.
    (**Default**: `nothing`)
- `info::Union{Nothing, Face}`: Face of the label of the information level.
    (**Default**: `nothing`)
- `warn::Union{Nothing, Face}`: Face of the label of the warning level.
    (**Default**: `nothing`)
- `error::Union{Nothing, Face}`: Face of the label of the error level.
    (**Default**: `nothing`)
- `time::Union{Nothing, Face}`: Face of the time.
    (**Default**: `nothing`)
- `message::Union{Nothing, Face}`: Face of the message.
    (**Default**: `nothing`)
- `key::Union{Nothing, Face}`: Face of the keys.
    (**Default**: `nothing`)
- `value::Union{Nothing, Face}`: Face of the values.
    (**Default**: `nothing`)
- `guide::Union{Nothing, Face}`: Face of the guide lines.
    (**Default**: `nothing`)
- `source::Union{Nothing, Face}`: Face of the source.
    (**Default**: `nothing`)
"""
@kwdef struct LogStyle
    debug::Union{Nothing, Face}   = nothing
    info::Union{Nothing, Face}    = nothing
    warn::Union{Nothing, Face}    = nothing
    error::Union{Nothing, Face}   = nothing
    time::Union{Nothing, Face}    = nothing
    message::Union{Nothing, Face} = nothing
    key::Union{Nothing, Face}     = nothing
    value::Union{Nothing, Face}   = nothing
    guide::Union{Nothing, Face}   = nothing
    source::Union{Nothing, Face}  = nothing
end

"Log format with one key-value pair per line, joined by guide lines."
const log_format__tree = LogFormat(; arrangement = :tree)

"Log format with the key-value pairs after the message."
const log_format__inline = LogFormat(; arrangement = :inline)

"Log format with fixed columns for time, level, source, and message."
const log_format__columns = LogFormat(; arrangement = :columns, show_source = true)

"Log format that uses only ASCII characters."
const log_format__ascii = LogFormat(; guides = :ascii)

function default_element_theme(::Type{LogFormat})
    return LogFormat(;
        arrangement  = :tree,
        show_time    = true,
        show_level   = true,
        show_source  = false,
        time_format  = "HH:MM:SS.sss",
        time_unit    = "s",
        level_labels = Pair{LogLevel, String}[],
        guides       = :single,
    )
end

function default_element_theme(::Type{LogStyle})
    return LogStyle(;
        debug  = _face(; foreground = :blue, weight = :bold),
        info   = _face(; foreground = :cyan, weight = :bold),
        warn   = _face(; foreground = :yellow, weight = :bold),
        error  = _face(; foreground = :red, weight = :bold),
        time   = _face(; foreground = :bright_black),
        key    = _face(; foreground = :bright_black),
        guide  = _face(; foreground = :bright_black),
        source = _face(; foreground = :bright_black),
    )
end

ascii_element_theme(::Type{LogFormat}) = log_format__ascii

"""
    struct LogRecord <: AbstractElement

Element that shows one log record: time, level, message, and key-value pairs. It is what
[`PrettyLogger`](@ref) prints, and it can be used on its own.

    LogRecord(level, message::AbstractString, [pairs]; kwargs...) -> LogRecord

Create a record. `level` is a `Logging.LogLevel` or one of the symbols `:debug`, `:info`,
`:warn`, and `:error`. `pairs` holds the key-value pairs of the record: a vector or tuple
of `key => value` pairs, a `NamedTuple`, or a dictionary. A value that is an element is
rendered as a nested block under its key; any other value is shown with its compact text
representation, indented under the key when it has several lines.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | The message.                                                   |
| `layout`  | Width `Fit()`; overflow `:wrap`.                               |
| `format`  | [`LogFormat`](@ref).                                           |
| `style`   | [`LogStyle`](@ref).                                            |

# Keywords

- `time::Any`: Time of the record. A `Dates.TimeType` is formatted with the time format; a
    number, such as a simulation time, is followed by the time unit of the format; anything
    else is shown as text. `nothing` omits the time.
    (**Default**: `nothing`)
- `source::Union{Nothing, AbstractString}`: Where the record was created, typically
    module, file, and line.
    (**Default**: `nothing`)
- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, LogFormat}`: Shapes. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::LogStyle`: Faces.
    (**Default**: `LogStyle()`)
- Any field of [`Layout`](@ref) or [`LogFormat`](@ref) can be passed as a flat keyword.

# Extended help

## Throws

- `ArgumentError`: If `level` is a symbol that does not name a standard level.

## Examples

```julia
LogRecord(
    :info,
    "Propagation started",
    ["orbit" => :sso, "step" => 0.5];
    time = Dates.now(),
    arrangement = :inline,
)
```
"""
struct LogRecord <: AbstractElement
    content::StyledLine
    layout::Layout
    format::LogFormat
    style::LogStyle
    level::LogLevel
    pairs::Vector{Pair{String, AbstractElement}}
    time::Any
    source::Union{Nothing, String}
end

function LogRecord(
    level::Union{LogLevel, Symbol},
    message::AbstractString,
    @nospecialize(pairs::Union{AbstractVector, Tuple, NamedTuple, AbstractDict} = ());
    time = nothing,
    source::Union{Nothing, AbstractString} = nothing,
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, LogFormat} = nothing,
    style::LogStyle = LogStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(LogFormat, layout, format, kwargs)

    return LogRecord(
        _styled(message),
        lowered_layout,
        lowered_format,
        style,
        _log__level(level),
        _log__entries(pairs),
        time,
        isnothing(source) ? nothing : String(source),
    )
end

default_overflow(::LogRecord) = :wrap

function measure_content(el::LogRecord, ctx::RenderContext)
    # A record is measured by rendering it without limit. The block is kept, because a nested
    # record is measured again at each level.
    block = _log__kept_block(el, ctx)

    if isnothing(block)
        block = _log__render(el, ctx, nothing)
        ctx._cache[el.pairs] = (el, block)
    end

    prefix = textwidth(_log__prefix(el, themed_format(el, ctx), themed_style(el, ctx)))

    return Measurement(min(prefix + 8, block.width), block.width)
end

function render_content(
    el::LogRecord, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    # If the values are plain text, the block created when the record was measured is the
    # result for every width in which it fits. Other values can depend on the width.
    block = _log__kept_block(el, ctx)

    if !isnothing(block) && block.width <= width && _log__is_text(el)
        return block
    end

    return _log__render(el, ctx, width)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _log__entries(data) -> Vector{Pair{String, AbstractElement}}

Convert the keys of `data` to strings and its values to elements.
"""
function _log__entries(@nospecialize(data))
    entries = Pair{String, AbstractElement}[]

    for (k, v) in _pairs(data)
        push!(entries, string(k) => _value_element(v))
    end

    return entries
end

"""
    _log__is_text(el::LogRecord) -> Bool

Return whether every value of the record `el` is text without a layout of its own.
"""
function _log__is_text(el::LogRecord)
    return all(p -> last(p) isa TextBlock && last(p).layout === _DEFAULT_LAYOUT, el.pairs)
end

"""
    _log__kept_block(el::LogRecord, ctx::RenderContext) -> Union{Nothing, RenderedBlock}

Return the block kept in the context `ctx` when the record `el` was measured, or `nothing` if
it was not measured.
"""
function _log__kept_block(el::LogRecord, ctx::RenderContext)
    # NOTE: The key is the vector of pairs, because hashing a whole record is about 5 times
    # slower. Two records can share that vector; hence, the record must be compared.
    kept = get(ctx._cache, el.pairs, nothing)
    kept isa Tuple{LogRecord, RenderedBlock} && first(kept) === el && return last(kept)

    return nothing
end

"""
    _log__level(level::Union{LogLevel, Symbol}) -> LogLevel

Convert `level` to a `LogLevel`. The accepted symbols are `:debug`, `:info`, `:warn`, and
`:error`.
"""
_log__level(level::LogLevel) = level

function _log__level(level::Symbol)
    level === :debug && return Logging.Debug
    level === :info && return Logging.Info
    level === :warn && return Logging.Warn
    level === :error && return Logging.Error

    return throw(
        ArgumentError(
            "Invalid log level `:$level`. The valid symbols are: :debug, :info, :warn, " *
            ":error.",
        ),
    )
end

"""
    _log__level_label(level::LogLevel, fmt::LogFormat) -> String

Return the label of `level` for the resolved format `fmt`.
"""
function _log__level_label(level::LogLevel, fmt::LogFormat)
    for (l, label) in fmt.level_labels
        l == level && return label
    end

    level == Logging.Debug && return "Debug"
    level == Logging.Info && return "Info"
    level == Logging.Warn && return "Warning"
    level == Logging.Error && return "Error"

    return string(level)
end

"""
    _log__level_face(level::LogLevel, sty::LogStyle) -> Union{Nothing, Face}

Return the face of the label of `level` in the resolved style `sty`.
"""
function _log__level_face(level::LogLevel, sty::LogStyle)
    level >= Logging.Error && return sty.error
    level >= Logging.Warn && return sty.warn
    level >= Logging.Info && return sty.info
    return sty.debug
end

"""
    _log__time_text(time, fmt::LogFormat) -> String

Return the text of the `time` of a record for the resolved format `fmt`.
"""
function _log__time_text(@nospecialize(time), fmt::LogFormat)
    time isa Dates.TimeType && return Dates.format(time, fmt.time_format)

    if time isa Real
        text = sprint(print, time; context = :compact => true)
        return isempty(fmt.time_unit) ? text : text * " " * fmt.time_unit
    end

    return string(time)
end

"""
    _log__prefix(el::LogRecord, fmt::LogFormat, sty::LogStyle) -> StyledLine

Return what precedes the message of the record `el`: time, level, and, in the `:columns`
arrangement, source. Each part that is present is followed by one space.
"""
function _log__prefix(el::LogRecord, fmt::LogFormat, sty::LogStyle)
    parts = Any[]

    if fmt.show_time && !isnothing(el.time)
        push!(parts, _apply_face(_log__time_text(el.time, fmt), sty.time), " ")
    end

    if fmt.show_level
        label = _log__level_label(el.level, fmt)
        face  = _log__level_face(el.level, sty)
        push!(
            parts,
            _apply_face(label, face),
            _spaces(_LOG_LEVEL_WIDTH - textwidth(label)),
            " ",
        )
    end

    if fmt.arrangement === :columns && fmt.show_source
        source = _fit(_styled(something(el.source, "")), _LOG_SOURCE_WIDTH, :l)
        push!(parts, _apply_face(source, sty.source), " ")
    end

    return _concat(parts)
end

"""
    _log__render(el::LogRecord, ctx::RenderContext, width::Union{Nothing, Int}) -> RenderedBlock

Render the record `el` in at most `width` columns, or without limit if it is `nothing`.
"""
function _log__render(el::LogRecord, ctx::RenderContext, width::Union{Nothing, Int})
    fmt    = themed_format(el, ctx)
    sty    = themed_style(el, ctx)
    prefix = _log__prefix(el, fmt, sty)
    offset = textwidth(prefix)
    indent = _styled(_spaces(offset))
    body   = isnothing(width) ? typemax(Int) >> 1 : max(width - offset, 1)
    lines  = StyledLine[]

    # In the arrangements other than the tree, the pairs follow the message.
    message = _apply_face(el.content, sty.message)

    if fmt.arrangement !== :tree
        parts = Any[message]

        for (i, (k, v)) in enumerate(el.pairs)
            push!(parts, _apply_face(i == 1 ? " (" : ", ", sty.key))
            push!(parts, _apply_face(k * ":", sty.key), " ")
            push!(parts, _apply_face(_log__inline_value(v, ctx), sty.value))
        end

        isempty(el.pairs) || push!(parts, _apply_face(")", sty.key))

        if fmt.arrangement === :inline && fmt.show_source && !isnothing(el.source)
            push!(parts, " ", _apply_face("@ " * el.source, sty.source))
        end

        message = _concat(parts)
    end

    for line in _split_lines(message), piece in _wrap(line, body)
        push!(lines, _concat(isempty(lines) ? prefix : indent, piece))
    end

    fmt.arrangement === :tree || return RenderedBlock(lines)

    # Each pair goes on its own line under the message. The source, if shown, is the last
    # entry.
    guides  = _TREE_GUIDES[fmt.guides]
    entries = Any[el.pairs...]
    fmt.show_source && !isnothing(el.source) && push!(entries, nothing)

    for (i, entry) in enumerate(entries)
        is_last = i == length(entries)
        corner  = is_last ? guides.last : guides.branch
        branch  = _apply_face(string(corner) * " ", sty.guide)
        below   = _apply_face(is_last ? "  " : string(guides.v) * " ", sty.guide)

        if isnothing(entry)
            source = _crop(
                _styled("@ " * el.source), max(body - 2, 1); mark = _ellipsis(ctx)
            )
            push!(lines, _concat(indent, branch, _apply_face(source, sty.source)))
            continue
        end

        key       = _apply_face(first(entry) * ":", sty.key)
        value     = last(entry)
        is_text   = value isa TextBlock
        available = max(is_text ? body - 2 - textwidth(key) - 1 : body - 4, 1)

        size = something(value.layout.width, default_width(value))

        # Without a limit, a value that would fill the width takes its natural width.
        if isnothing(width) && size isa Union{Fill, Fraction}
            available = max(measure(value, ctx).maximum, 1)
        end

        block = render(value, ctx, available)

        if is_text && _block_height(block) == 1
            # A value with a single line of text stays beside its key.
            text = _apply_face(_rstrip_unstyled(only(block.lines)), sty.value)
            push!(lines, _concat(indent, branch, key, " ", text))
            continue
        end

        # Any other value is a block under its key.
        push!(lines, _concat(indent, branch, key))

        for l in block.lines
            text = _apply_face(_rstrip_unstyled(l), sty.value)
            push!(lines, _concat(indent, below, "  ", text))
        end
    end

    return RenderedBlock(lines)
end

"""
    _log__inline_value(value::AbstractElement, ctx::RenderContext) -> StyledLine

Return the element `value` as a single line of text, for the arrangements in which the
pairs follow the message. Text keeps its first line; other elements are summarized.
"""
function _log__inline_value(value::AbstractElement, ctx::RenderContext)
    value isa TextBlock || return _styled(sprint(show, value))

    lines = _split_lines(value.content)
    length(lines) == 1 && return only(lines)

    return _concat(first(lines), _ellipsis(ctx))
end
