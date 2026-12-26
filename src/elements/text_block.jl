## Description #############################################################################
#
# Text element.
#
############################################################################################

public TextBlock, TextBlockStyle

"""
    struct TextBlockStyle

Faces of a [`TextBlock`](@ref). Unset fields are taken from the theme.

    TextBlockStyle(; kwargs...) -> TextBlockStyle

# Keywords

- `text::Union{Nothing, Face}`: Face of the text, applied beneath the annotations that the
    text already has.
    (**Default**: `nothing`)
"""
@kwdef struct TextBlockStyle
    text::Union{Nothing, Face} = nothing
end

"""
    struct TextBlock <: AbstractElement

Element that shows text. Strings given as content to other elements are converted to it.

    TextBlock(text::AbstractString; kwargs...) -> TextBlock

Create a text element from `text`, which may span several lines and may be an annotated
string (for example from `styled"…"`). Each line is aligned inside the box according to
the layout alignment.

| Part      | Value                                                        |
|:----------|:-------------------------------------------------------------|
| `content` | The text.                                                    |
| `layout`  | Width `Fit()`; overflow `:wrap`.                             |
| `format`  | `nothing`.                                                   |
| `style`   | [`TextBlockStyle`](@ref).                                    |

# Keywords

- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `style::TextBlockStyle`: Faces.
    (**Default**: `TextBlockStyle()`)
- Any field of [`Layout`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
TextBlock("A long paragraph..."; width = Fixed(30), alignment = :c)
```
"""
struct TextBlock <: AbstractElement
    content::StyledLine
    layout::Layout
    format::Nothing
    style::TextBlockStyle
end

function TextBlock(
    text::AbstractString;
    layout::Union{Nothing, Layout} = nothing,
    style::TextBlockStyle = TextBlockStyle(),
    kwargs...,
)
    lowered_layout, _ = _lower_options(Nothing, layout, nothing, kwargs)
    return TextBlock(_styled(text), lowered_layout, nothing, style)
end

default_overflow(::TextBlock) = :wrap

function measure_content(el::TextBlock, ctx::RenderContext)
    lines = _split_lines(el.content)
    hi    = maximum(textwidth, lines)

    # Wrapped text can be as narrow as its longest word; cropped text as one cell.
    lo = _overflow(el) === :wrap ? maximum(_longest_word_width, lines) : min(hi, 1)

    return Measurement(lo, hi)
end

function render_content(
    el::TextBlock, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    overflow = _overflow(el)
    face     = themed_style(el, ctx).text
    lines    = StyledLine[]

    for line in _split_lines(el.content)
        if overflow === :wrap
            append!(lines, _wrap(line, width))
        elseif overflow === :ellipsis
            push!(lines, _crop(line, width; mark = _ellipsis(ctx)))
        else
            push!(lines, _crop(line, width))
        end
    end

    # Each line is aligned inside the block, which is as wide as the widest line.
    block_width = min(maximum(textwidth, lines), max(width, 0))
    alignment   = el.layout.alignment

    fitted = StyledLine[_fit(_apply_face(l, face), block_width, alignment) for l in lines]

    return RenderedBlock(fitted, block_width, Val(:trusted))
end
