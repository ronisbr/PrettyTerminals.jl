## Description #############################################################################
#
# Log buffer (mutable state) and log view (element that shows its latest records).
#
############################################################################################

public LogBuffer, LogView

"""
    mutable struct LogBuffer

Bounded queue with the latest log records. It is the mutable state behind a
[`LogView`](@ref): a [`PrettyLogger`](@ref) created with the keyword `buffer` stores its
records here instead of printing them.

    LogBuffer(capacity::Integer = 1000) -> LogBuffer

Create a buffer that keeps at most `capacity` records. When it is full, the oldest record
is dropped for each new one; records that must be kept should also be sent elsewhere, for
example to a file logger.

The supported operations are `push!`, `empty!`, `length`, `isempty`, and `collect`, which
returns a snapshot of the records from the oldest to the newest. All of them can be called
from any task.
"""
mutable struct LogBuffer
    const capacity::Int

    # == Private Fields ====================================================================

    const _records::Vector{LogRecord}
    const _lock::ReentrantLock

    # == Constructors ======================================================================

    function LogBuffer(capacity::Integer = 1000)
        capacity < 1 && throw(ArgumentError("The capacity must be greater than 0."))
        return new(capacity, LogRecord[], ReentrantLock())
    end
end

function Base.push!(buffer::LogBuffer, record::LogRecord)
    @lock buffer._lock begin
        length(buffer._records) >= buffer.capacity && popfirst!(buffer._records)
        push!(buffer._records, record)
    end

    return buffer
end

function Base.empty!(buffer::LogBuffer)
    @lock buffer._lock empty!(buffer._records)
    return buffer
end

Base.length(buffer::LogBuffer) = @lock buffer._lock length(buffer._records)
Base.isempty(buffer::LogBuffer) = length(buffer) == 0
Base.collect(buffer::LogBuffer) = @lock buffer._lock copy(buffer._records)

function Base.show(io::IO, buffer::LogBuffer)
    print(io, "LogBuffer(", length(buffer), "/", buffer.capacity, ")")
    return nothing
end

"""
    struct LogView <: AbstractElement

Pane with the latest log records, for dashboards in which the log shares the live region
with other elements.

    LogView(records; kwargs...) -> LogView

Create the element from `records`, a [`LogBuffer`](@ref) or a vector of
[`LogRecord`](@ref)s. A buffer is read at this moment: the element is an immutable
snapshot, so the view of a live region must create a new `LogView` for each frame.

The pane shows as many of the latest records as fit in its height, with the newest at the
bottom.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | Vector of records, from the oldest to the newest.              |
| `layout`  | Width `Fill(1)`; height `Fixed(8)`; overflow `:crop`.          |
| `format`  | `nothing`. Each record has its own format.                     |
| `style`   | `nothing`. Each record has its own style.                      |

# Keywords

- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- Any field of [`Layout`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
buffer = LogBuffer(200)

live() do region
    set_view!(region) do
        HStack(Panel(LogView(buffer; height = Fixed(6)); title = "Log"), status_panel(sim))
    end

    with_logger(PrettyLogger(; buffer)) do
        run_simulation(sim)
    end
end
```
"""
struct LogView <: AbstractElement
    content::Vector{LogRecord}
    layout::Layout
    format::Nothing
    style::Nothing
end

function LogView(
    records::Union{LogBuffer, AbstractVector{LogRecord}};
    layout::Union{Nothing, Layout} = nothing,
    kwargs...,
)
    lowered_layout, _ = _lower_options(Nothing, layout, nothing, kwargs)
    return LogView(collect(records), lowered_layout, nothing, nothing)
end

default_width(::LogView) = Fill(1)
default_height(::LogView) = Fixed(8)

function measure_content(el::LogView, ctx::RenderContext)
    lo = 0
    hi = 0

    # In a live region, the measurements of the previous frames are used.
    kept = get(ctx._cache, _KEPT_MEASUREMENTS, nothing)::Union{Nothing, _KeptMeasurements}
    isnothing(kept) || (kept.num_used += length(el.content))

    for record in el.content
        m  = isnothing(kept) ? measure(record, ctx) : _log_view__measure!(kept, record, ctx)
        lo = max(lo, m.minimum)
        hi = max(hi, m.maximum)
    end

    return Measurement(lo, hi)
end

function render_content(
    el::LogView, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    # Render from the newest record backward until the pane is full.
    limit = something(height, typemax(Int))
    lines = StyledLine[]

    for record in Iterators.reverse(el.content)
        length(lines) >= limit && break
        block = render(record, ctx, width)
        prepend!(lines, block.lines)
    end

    # The first record shown may be cut at the top.
    length(lines) > limit && (lines = lines[(end - limit + 1):end])

    return RenderedBlock(lines, max(width, 0))
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _log_view__measure!(kept::_KeptMeasurements, record::LogRecord, ctx::RenderContext) -> Measurement

Return the measurement of the `record`, taking it from `kept` or adding it there. The records
with values other than text are always measured, because their elements can refer to data that
changes.
"""
function _log_view__measure!(kept::_KeptMeasurements, record::LogRecord, ctx::RenderContext)
    # NOTE: See `_log__kept_block` for the choice of the key.
    entry = get(kept.records, record.pairs, nothing)

    if entry isa Tuple{LogRecord, Measurement} && first(entry) === record
        return last(entry)
    end

    m = measure(record, ctx)
    _log__is_text(record) && (kept.records[record.pairs] = (record, m))

    return m
end
