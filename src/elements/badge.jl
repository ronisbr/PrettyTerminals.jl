## Description #############################################################################
#
# Badge element: a one-line inline tag.
#
############################################################################################

public Badge, BadgeFormat, BadgeStyle, badge_format__plain, badge_format__brackets

"""
    struct BadgeFormat

Shapes of a [`Badge`](@ref). Unset fields are taken from the theme.

    BadgeFormat(; kwargs...) -> BadgeFormat

# Keywords

- `left_cap::Union{Nothing, String}`: Text written before the badge text.
    (**Default**: `nothing`)
- `right_cap::Union{Nothing, String}`: Text written after the badge text.
    (**Default**: `nothing`)
- `inner_padding::Union{Nothing, Int}`: Number of spaces between each cap and the text.
    (**Default**: `nothing`)
"""
@kwdef struct BadgeFormat
    left_cap::Union{Nothing, String} = nothing
    right_cap::Union{Nothing, String} = nothing
    inner_padding::Union{Nothing, Int} = nothing

    # == Constructors ======================================================================

    function BadgeFormat(left_cap, right_cap, inner_padding)
        !isnothing(inner_padding) &&
            inner_padding < 0 &&
            throw(ArgumentError("The inner padding of a badge must not be negative."))

        return new(
            isnothing(left_cap) ? nothing : String(left_cap),
            isnothing(right_cap) ? nothing : String(right_cap),
            inner_padding,
        )
    end
end

"""
    struct BadgeStyle

Faces of a [`Badge`](@ref). Unset fields are taken from the theme.

    BadgeStyle(; kwargs...) -> BadgeStyle

# Keywords

- `badge::Union{Nothing, Face}`: Face of the whole badge.
    (**Default**: `nothing`)
"""
@kwdef struct BadgeStyle
    badge::Union{Nothing, Face} = nothing
end

"Badge format without caps, which relies on the face to stand out."
const badge_format__plain = BadgeFormat(; left_cap = "", right_cap = "", inner_padding = 1)

"Badge format delimited by square brackets, which is readable without colors."
const badge_format__brackets = BadgeFormat(;
    left_cap = "[", right_cap = "]", inner_padding = 0
)

default_element_theme(::Type{BadgeFormat}) = badge_format__plain
default_element_theme(::Type{BadgeStyle}) =
    BadgeStyle(; badge = _face(; weight = :bold, inverse = true))

"""
    struct Badge <: AbstractElement

One-line inline tag.

    Badge(text::AbstractString; kwargs...) -> Badge

Create a badge with the first line of `text`.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | The text.                                                      |
| `layout`  | Width `Fit()`; overflow `:crop`.                               |
| `format`  | [`BadgeFormat`](@ref).                                         |
| `style`   | [`BadgeStyle`](@ref).                                          |

# Keywords

- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, BadgeFormat}`: Shapes. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::BadgeStyle`: Faces.
    (**Default**: `BadgeStyle()`)
- Any field of [`Layout`](@ref) or [`BadgeFormat`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
face = Face(; background = :green, foreground = :black)

Badge("PASS"; style = BadgeStyle(; badge = face))
```
"""
struct Badge <: AbstractElement
    content::StyledLine
    layout::Layout
    format::BadgeFormat
    style::BadgeStyle
end

function Badge(
    text::AbstractString;
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, BadgeFormat} = nothing,
    style::BadgeStyle = BadgeStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(BadgeFormat, layout, format, kwargs)
    content = first(_split_lines(text))
    return Badge(content, lowered_layout, lowered_format, style)
end

function measure_content(el::Badge, ctx::RenderContext)
    w = textwidth(_badge__line(el, ctx))
    return Measurement(w, w)
end

function render_content(
    el::Badge, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    return RenderedBlock(StyledLine[_badge__line(el, ctx)])
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _badge__line(el::Badge, ctx::RenderContext) -> StyledLine

Return the single line of the badge `el`: caps, inner padding, and text with the badge
face beneath.
"""
function _badge__line(el::Badge, ctx::RenderContext)
    fmt = themed_format(el, ctx)
    sty = themed_style(el, ctx)
    pad = _spaces(fmt.inner_padding)

    return _apply_face(
        _concat(fmt.left_cap, pad, el.content, pad, fmt.right_cap), sty.badge
    )
end
