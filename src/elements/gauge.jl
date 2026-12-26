## Description #############################################################################
#
# Gauge element: how much of something is complete.
#
############################################################################################

public Gauge, GaugeFormat, GaugeStyle
public gauge_format__line, gauge_format__blocks, gauge_format__ascii

"""
    struct GaugeFormat

Shapes of a [`Gauge`](@ref). Unset fields are taken from the theme.

    GaugeFormat(; kwargs...) -> GaugeFormat

# Keywords

- `filled::Union{Nothing, String}`: Text that fills one cell of the completed part.
    (**Default**: `nothing`)
- `track::Union{Nothing, String}`: Text that fills one cell of the remaining part.
    (**Default**: `nothing`)
- `track_start::Union{Nothing, String}`: Text of the first cell of the remaining part.
    (**Default**: `nothing`)
- `show_percentage::Union{Nothing, Bool}`: Whether the percentage is written after the
    gauge.
    (**Default**: `nothing`)
"""
@kwdef struct GaugeFormat
    filled::Union{Nothing, String}        = nothing
    track::Union{Nothing, String}         = nothing
    track_start::Union{Nothing, String}   = nothing
    show_percentage::Union{Nothing, Bool} = nothing

    # == Constructors ======================================================================

    function GaugeFormat(filled, track, track_start, show_percentage)
        for s in (filled, track, track_start)
            !isnothing(s) &&
                textwidth(s) != 1 &&
                throw(ArgumentError("The gauge characters must have a display width of 1."))
        end

        return new(
            isnothing(filled) ? nothing : String(filled),
            isnothing(track) ? nothing : String(track),
            isnothing(track_start) ? nothing : String(track_start),
            show_percentage,
        )
    end
end

"""
    struct GaugeStyle

Faces of a [`Gauge`](@ref). Unset fields are taken from the theme.

    GaugeStyle(; kwargs...) -> GaugeStyle

# Keywords

- `filled::Union{Nothing, Face}`: Face of the completed part.
    (**Default**: `nothing`)
- `track::Union{Nothing, Face}`: Face of the remaining part.
    (**Default**: `nothing`)
- `label::Union{Nothing, Face}`: Face of the label and of the percentage.
    (**Default**: `nothing`)
"""
@kwdef struct GaugeStyle
    filled::Union{Nothing, Face} = nothing
    track::Union{Nothing, Face}  = nothing
    label::Union{Nothing, Face}  = nothing
end

"Gauge format drawn with a thick line."
const gauge_format__line = GaugeFormat(; filled = "━", track = "━", track_start = "╺")

"Gauge format drawn with block characters."
const gauge_format__blocks = GaugeFormat(; filled = "█", track = "░", track_start = "░")

"Gauge format that uses only ASCII characters."
const gauge_format__ascii = GaugeFormat(; filled = "#", track = "-", track_start = "-")

function default_element_theme(::Type{GaugeFormat})
    return GaugeFormat(;
        filled = "━", track = "━", track_start = "╺", show_percentage = true
    )
end

function default_element_theme(::Type{GaugeStyle})
    return GaugeStyle(;
        filled = _face(; foreground = :green), track = _face(; foreground = :bright_black)
    )
end

ascii_element_theme(::Type{GaugeFormat}) = gauge_format__ascii

"""
    struct Gauge <: AbstractElement

Static gauge that shows how much of something is complete. It is also the visual used by
progress bars.

    Gauge(ratio::Real; kwargs...) -> Gauge

Create a gauge for `ratio`, which is clamped to the interval [0, 1]. A `NaN` is taken
as 0.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | The ratio.                                                     |
| `layout`  | Width `Fill(1)`; overflow `:crop`.                             |
| `format`  | [`GaugeFormat`](@ref).                                         |
| `style`   | [`GaugeStyle`](@ref).                                          |

# Keywords

- `label::Union{Nothing, AbstractString}`: Text written before the gauge.
    (**Default**: `nothing`)
- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, GaugeFormat}`: Shapes. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::GaugeStyle`: Faces.
    (**Default**: `GaugeStyle()`)
- Any field of [`Layout`](@ref) or [`GaugeFormat`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
Gauge(0.58; label = "Disk", width = Fixed(40))
```
"""
struct Gauge <: AbstractElement
    content::Float64
    layout::Layout
    format::GaugeFormat
    style::GaugeStyle
    label::Union{Nothing, StyledLine}
end

function Gauge(
    ratio::Real;
    label::Union{Nothing, AbstractString} = nothing,
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, GaugeFormat} = nothing,
    style::GaugeStyle = GaugeStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(GaugeFormat, layout, format, kwargs)

    return Gauge(
        isnan(ratio) ? 0.0 : clamp(Float64(ratio), 0.0, 1.0),
        lowered_layout,
        lowered_format,
        style,
        isnothing(label) ? nothing : first(_split_lines(label)),
    )
end

default_width(::Gauge) = Fill(1)

function measure_content(el::Gauge, ctx::RenderContext)
    fmt   = themed_format(el, ctx)
    extra = _gauge__extra_width(el, fmt)
    return Measurement(extra + 1, extra + 20)
end

function render_content(
    el::Gauge, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    fmt       = themed_format(el, ctx)
    sty       = themed_style(el, ctx)
    bar_width = max(width - _gauge__extra_width(el, fmt), 1)
    filled    = clamp(round(Int, el.content * bar_width), 0, bar_width)
    parts     = Any[]

    isnothing(el.label) || push!(parts, _apply_face(el.label, sty.label), " ")

    push!(parts, _apply_face(fmt.filled^filled, sty.filled))

    if filled < bar_width
        track = fmt.track_start * fmt.track^(bar_width - filled - 1)
        push!(parts, _apply_face(track, sty.track))
    end

    if fmt.show_percentage
        percentage = lpad(round(Int, 100 * el.content), 4) * "%"
        push!(parts, _apply_face(percentage, sty.label))
    end

    return RenderedBlock(StyledLine[_concat_all(parts)])
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _gauge__extra_width(el::Gauge, fmt::GaugeFormat) -> Int

Return the number of columns of the gauge `el` that are not part of the bar, for the
resolved format `fmt`: label and percentage.
"""
function _gauge__extra_width(el::Gauge, fmt::GaugeFormat)
    label = isnothing(el.label) ? 0 : textwidth(el.label) + 1
    return label + (fmt.show_percentage ? 5 : 0)
end
