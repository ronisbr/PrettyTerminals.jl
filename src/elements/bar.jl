## Description #############################################################################
#
# Bar element: a static horizontal bar chart.
#
############################################################################################

public Bar, BarFormat, BarStyle, bar_format__blocks, bar_format__ascii

# Characters that fill one to seven eighths of a cell from the left.
const _EIGHTH_BLOCKS = ('▏', '▎', '▍', '▌', '▋', '▊', '▉')

"""
    struct BarFormat <: _ElementOptions

Shapes of a [`Bar`](@ref). Unset fields are taken from the theme.

    BarFormat(; kwargs...) -> BarFormat

# Keywords

- `fill::Union{Nothing, String}`: Text that fills one cell of a bar.
    (**Default**: `nothing`)
- `fractional::Union{Nothing, Bool}`: Whether the end of each bar is drawn with partial
    block characters, which gives a resolution of one eighth of a cell.
    (**Default**: `nothing`)
- `show_values::Union{Nothing, Bool}`: Whether the value is written after each bar.
    (**Default**: `nothing`)
"""
@kwdef struct BarFormat <: _ElementOptions
    fill::Union{Nothing, String}      = nothing
    fractional::Union{Nothing, Bool}  = nothing
    show_values::Union{Nothing, Bool} = nothing

    # == Constructors ======================================================================

    function BarFormat(fill, fractional, show_values)
        textwidth(something(fill, " ")) != 1 &&
            throw(ArgumentError("The bar fill must have a display width of 1."))
        return new(fill, fractional, show_values)
    end
end

"""
    struct BarStyle <: _ElementOptions

Faces of a [`Bar`](@ref). Unset fields are taken from the theme.

    BarStyle(; kwargs...) -> BarStyle

# Keywords

- `bar::Union{Nothing, Face}`: Face of the bars.
    (**Default**: `nothing`)
- `label::Union{Nothing, Face}`: Face of the labels.
    (**Default**: `nothing`)
- `value::Union{Nothing, Face}`: Face of the values.
    (**Default**: `nothing`)
"""
@kwdef struct BarStyle <: _ElementOptions
    bar::Union{Nothing, Face}   = nothing
    label::Union{Nothing, Face} = nothing
    value::Union{Nothing, Face} = nothing
end

"Bar format drawn with block characters."
const bar_format__blocks = BarFormat(; fill = "█", fractional = true)

"Bar format that uses only ASCII characters."
const bar_format__ascii = BarFormat(; fill = "#", fractional = false)

function default_element_theme(::Type{BarFormat})
    return BarFormat(; fill = "█", fractional = true, show_values = true)
end

function default_element_theme(::Type{BarStyle})
    return BarStyle(;
        bar = _face(; foreground = :blue), value = _face(; foreground = :bright_black)
    )
end

ascii_element_theme(::Type{BarFormat}) = bar_format__ascii

"""
    struct Bar <: AbstractElement

Static horizontal bar chart.

    Bar(data; kwargs...) -> Bar

Create a bar chart from `data`: a vector or tuple of `label => value` pairs, a
`NamedTuple`, or a dictionary. Values must be real numbers; negative values are drawn as
empty bars. The bars are scaled so that the largest value, or `maximum` if given, takes
the whole length available.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | Vector of label => value pairs.                                |
| `layout`  | Width `Fit()`, with bars up to 30 cells; overflow `:crop`.     |
| `format`  | [`BarFormat`](@ref).                                           |
| `style`   | [`BarStyle`](@ref).                                            |

# Keywords

- `maximum::Union{Nothing, Real}`: Value that corresponds to a full bar. `nothing` uses
    the largest value.
    (**Default**: `nothing`)
- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, BarFormat}`: Shapes. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::BarStyle`: Faces.
    (**Default**: `BarStyle()`)
- Any field of [`Layout`](@ref) or [`BarFormat`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
Bar(["x" => 3.2, "y" => 1.5, "z" => 4.0]; width = Fixed(40))
```
"""
struct Bar <: AbstractElement
    content::Vector{Pair{StyledLine, Float64}}
    layout::Layout
    format::BarFormat
    style::BarStyle
    maximum::Union{Nothing, Float64}
    values::Vector{String}
end

function Bar(
    @nospecialize(data::Union{AbstractVector, Tuple, NamedTuple, AbstractDict});
    maximum::Union{Nothing, Real} = nothing,
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, BarFormat} = nothing,
    style::BarStyle = BarStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(BarFormat, layout, format, kwargs)
    content, values = _bar__content(data)

    return Bar(
        content,
        lowered_layout,
        lowered_format,
        style,
        isnothing(maximum) ? nothing : Float64(maximum),
        values,
    )
end

function measure_content(el::Bar, ctx::RenderContext)
    fmt   = themed_format(el, ctx)
    extra = _bar__label_width(el) + 1 + _bar__value_width(el, fmt)
    return Measurement(extra + 1, extra + 30)
end

function render_content(
    el::Bar, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    fmt         = themed_format(el, ctx)
    sty         = themed_style(el, ctx)
    label_width = _bar__label_width(el)
    value_width = _bar__value_width(el, fmt)
    bar_width   = max(width - label_width - 1 - value_width, 1)
    full        = something(el.maximum, maximum(last, el.content; init = 0.0))
    lines       = StyledLine[]

    for (i, (label, value)) in enumerate(el.content)
        ratio = full > 0 ? clamp(value / full, 0.0, 1.0) : 0.0
        bar   = _fractional_bar(ratio, bar_width, fmt.fill, fmt.fractional && ctx.unicode)
        parts = Any[]

        push!(parts, _spaces(label_width - textwidth(label)), _apply_face(label, sty.label))
        push!(parts, " ", _apply_face(bar, sty.bar))

        if fmt.show_values
            push!(parts, _spaces(bar_width - textwidth(bar) + 1))
            push!(parts, _apply_face(el.values[i], sty.value))
        end

        push!(lines, _concat_all(parts))
    end

    return RenderedBlock(lines)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _bar__content(data) -> Vector{Pair{StyledLine, Float64}}, Vector{String}

Return the labels of `data` with their values, and the values as they are written.
"""
function _bar__content(@nospecialize(data))
    content = Pair{StyledLine, Float64}[]
    values  = String[]

    for (k, v) in _pairs(data)
        v isa Real ||
            throw(ArgumentError("The values of a bar chart must be real numbers."))
        push!(content, _label(k) => Float64(v))
        push!(values, sprint(print, v; context = :compact => true))
    end

    return content, values
end

"""
    _fractional_bar(ratio::Float64, width::Int, fill::String, fractional::Bool) -> String

Return a bar that covers `ratio` (between 0 and 1) of `width` cells, made of `fill`. If
`fractional` is `true`, the end of the bar is drawn with a partial block character.
"""
function _fractional_bar(ratio::Float64, width::Int, fill::String, fractional::Bool)
    fractional || return fill^round(Int, ratio * width)

    eighths     = round(Int, ratio * width * 8)
    whole, rest = divrem(eighths, 8)

    return fill^whole * (rest > 0 ? string(_EIGHTH_BLOCKS[rest]) : "")
end

"""
    _bar__label_width(el::Bar) -> Int

Return the width of the label column of the bar chart `el`.
"""
_bar__label_width(el::Bar) = maximum(p -> textwidth(first(p)), el.content; init = 0)

"""
    _bar__value_width(el::Bar, fmt::BarFormat) -> Int

Return the width taken by the values of the bar chart `el`, including the space that
separates them from the bars, for the resolved format `fmt`.
"""
function _bar__value_width(el::Bar, fmt::BarFormat)
    fmt.show_values || return 0
    return maximum(textwidth, el.values; init = 0) + 1
end
