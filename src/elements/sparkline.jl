## Description #############################################################################
#
# Sparkline element: a one-line trend of a numeric series.
#
############################################################################################

public Sparkline, SparklineFormat, SparklineStyle
public sparkline_format__blocks, sparkline_format__ascii

"""
    struct SparklineFormat <: _ElementOptions

Shapes of a [`Sparkline`](@ref). Unset fields are taken from the theme.

    SparklineFormat(; kwargs...) -> SparklineFormat

# Keywords

- `levels::Union{Nothing, String}`: Characters used for the values, from the lowest to the
    highest. Each one must have a display width of 1.
    (**Default**: `nothing`)
"""
@kwdef struct SparklineFormat <: _ElementOptions
    levels::Union{Nothing, String} = nothing

    # == Constructors ======================================================================

    function SparklineFormat(levels)
        isnothing(levels) && return new(nothing)

        (isempty(levels) || any(c -> textwidth(c) != 1, levels)) && throw(
            ArgumentError(
                "The sparkline levels must be characters with a display width of 1."
            ),
        )

        return new(String(levels))
    end
end

"""
    struct SparklineStyle <: _ElementOptions

Faces of a [`Sparkline`](@ref). Unset fields are taken from the theme.

    SparklineStyle(; kwargs...) -> SparklineStyle

# Keywords

- `line::Union{Nothing, Face}`: Face of the sparkline.
    (**Default**: `nothing`)
"""
@kwdef struct SparklineStyle <: _ElementOptions
    line::Union{Nothing, Face} = nothing
end

"Sparkline format drawn with block characters."
const sparkline_format__blocks = SparklineFormat(; levels = "▁▂▃▄▅▆▇█")

"Sparkline format that uses only ASCII characters."
const sparkline_format__ascii = SparklineFormat(; levels = "_.-=*#")

default_element_theme(::Type{SparklineFormat}) = sparkline_format__blocks
default_element_theme(::Type{SparklineStyle}) =
    SparklineStyle(; line = _face(; foreground = :cyan))
ascii_element_theme(::Type{SparklineFormat}) = sparkline_format__ascii

"""
    struct Sparkline <: AbstractElement

One-line trend of a numeric series.

    Sparkline(series::AbstractVector{<:Real}; kwargs...) -> Sparkline

Create a sparkline from `series`. Each value takes one cell; when the series is longer
than the width, consecutive values are averaged. Values that are not finite are shown as
blanks.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | The series.                                                    |
| `layout`  | Width `Fit()`; overflow `:crop`.                               |
| `format`  | [`SparklineFormat`](@ref).                                     |
| `style`   | [`SparklineStyle`](@ref).                                      |

# Keywords

- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, SparklineFormat}`: Shapes. It cannot be combined with flat
    format keywords.
    (**Default**: `nothing`)
- `style::SparklineStyle`: Faces.
    (**Default**: `SparklineStyle()`)
- Any field of [`Layout`](@ref) or [`SparklineFormat`](@ref) can be passed as a flat
    keyword.

# Extended help

## Examples

```julia
Sparkline([1, 3, 2, 5, 8, 4, 6])
```
"""
struct Sparkline <: AbstractElement
    content::Vector{Float64}
    layout::Layout
    format::SparklineFormat
    style::SparklineStyle
end

function Sparkline(
    series::AbstractVector{<:Real};
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, SparklineFormat} = nothing,
    style::SparklineStyle = SparklineStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(SparklineFormat, layout, format, kwargs)
    return Sparkline(collect(Float64, series), lowered_layout, lowered_format, style)
end

function measure_content(el::Sparkline, ctx::RenderContext)
    n = length(el.content)
    return Measurement(min(n, 1), n)
end

function render_content(
    el::Sparkline, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    fmt    = themed_format(el, ctx)
    sty    = themed_style(el, ctx)
    levels = collect(fmt.levels)
    series = _sparkline__resample(el.content, max(width, 1))
    finite = filter(isfinite, series)
    lo     = minimum(finite; init = Inf)
    hi     = maximum(finite; init = -Inf)
    span   = hi - lo
    buf    = IOBuffer()

    for v in series
        if !isfinite(v)
            print(buf, ' ')
        elseif span <= 0
            print(buf, levels[(length(levels) + 1) ÷ 2])
        else
            index = 1 + floor(Int, (v - lo) / span * (length(levels) - 1) + 0.5)
            print(buf, levels[clamp(index, 1, length(levels))])
        end
    end

    return RenderedBlock(StyledLine[_apply_face(String(take!(buf)), sty.line)])
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _sparkline__resample(series::Vector{Float64}, width::Int) -> Vector{Float64}

Return `series` reduced to at most `width` values by averaging the finite values of
consecutive groups. A group without finite values yields `NaN`.
"""
function _sparkline__resample(series::Vector{Float64}, width::Int)
    n = length(series)
    n <= width && return series

    result = Vector{Float64}(undef, width)

    for k in 1:width
        first_index = (k - 1) * n ÷ width + 1
        last_index  = k * n ÷ width
        total       = 0.0
        count       = 0

        for i in first_index:last_index
            isfinite(series[i]) || continue
            total += series[i]
            count += 1
        end

        result[k] = count > 0 ? total / count : NaN
    end

    return result
end
