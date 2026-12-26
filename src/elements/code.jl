## Description #############################################################################
#
# Code element: source code with optional line numbers and syntax highlighting.
#
############################################################################################

public Code, CodeFormat, CodeStyle

"""
    struct CodeFormat

Shapes of a [`Code`](@ref). Unset fields are taken from the theme.

    CodeFormat(; kwargs...) -> CodeFormat

# Keywords

- `line_numbers::Union{Nothing, Bool}`: Whether the lines are numbered.
    (**Default**: `nothing`)
- `tab_width::Union{Nothing, Int}`: Number of spaces that replace each tab.
    (**Default**: `nothing`)
"""
@kwdef struct CodeFormat
    line_numbers::Union{Nothing, Bool} = nothing
    tab_width::Union{Nothing, Int}     = nothing

    # == Constructors ======================================================================

    function CodeFormat(line_numbers, tab_width)
        !isnothing(tab_width) &&
            tab_width < 0 &&
            throw(ArgumentError("The tab width must not be negative."))
        return new(line_numbers, tab_width)
    end
end

"""
    struct CodeStyle

Faces of a [`Code`](@ref). Unset fields are taken from the theme.

    CodeStyle(; kwargs...) -> CodeStyle

# Keywords

- `line_number::Union{Nothing, Face}`: Face of the line numbers.
    (**Default**: `nothing`)
- `background::Union{Nothing, Face}`: Face applied beneath the whole block, typically with
    only a background color.
    (**Default**: `nothing`)
"""
@kwdef struct CodeStyle
    line_number::Union{Nothing, Face} = nothing
    background::Union{Nothing, Face}  = nothing
end

default_element_theme(::Type{CodeFormat}) =
    CodeFormat(; line_numbers = false, tab_width = 4)
default_element_theme(::Type{CodeStyle}) =
    CodeStyle(; line_number = _face(; foreground = :bright_black))

"""
    struct Code <: AbstractElement

Element that shows source code. Long lines are cut with a continuation mark by default;
set `overflow = :wrap` in the layout to wrap them instead.

    Code(source::AbstractString; kwargs...) -> Code

Create a code element from `source`.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | The source code.                                               |
| `layout`  | Width `Fit()`; overflow `:ellipsis`.                           |
| `format`  | [`CodeFormat`](@ref).                                          |
| `style`   | [`CodeStyle`](@ref).                                           |

# Keywords

- `language::Union{Nothing, AbstractString, Symbol}`: Language of the source. Syntax
    highlighting is applied to `"julia"`; any other language is shown without it.
    (**Default**: `nothing`)
- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, CodeFormat}`: Shapes. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::CodeStyle`: Faces.
    (**Default**: `CodeStyle()`)
- Any field of [`Layout`](@ref) or [`CodeFormat`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
Code("f(x) = 2x + 1"; language = "julia", line_numbers = true)
```
"""
struct Code <: AbstractElement
    content::String
    layout::Layout
    format::CodeFormat
    style::CodeStyle
    language::Union{Nothing, String}
end

function Code(
    source::AbstractString;
    language::Union{Nothing, AbstractString, Symbol} = nothing,
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, CodeFormat} = nothing,
    style::CodeStyle = CodeStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(CodeFormat, layout, format, kwargs)

    return Code(
        String(source),
        lowered_layout,
        lowered_format,
        style,
        isnothing(language) ? nothing : lowercase(string(language)),
    )
end

default_overflow(::Code) = :ellipsis

function measure_content(el::Code, ctx::RenderContext)
    fmt    = themed_format(el, ctx)
    lines  = _code__lines(el, fmt)
    gutter = _code__gutter_width(length(lines), fmt)
    hi     = maximum(textwidth, lines) + gutter
    lo     = _overflow(el) === :wrap ? gutter + 1 : min(hi, gutter + 1)

    return Measurement(lo, hi)
end

function render_content(
    el::Code, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    fmt        = themed_format(el, ctx)
    sty        = themed_style(el, ctx)
    overflow   = _overflow(el)
    source     = _code__lines(el, fmt)
    gutter     = _code__gutter_width(length(source), fmt)
    text_width = max(width - gutter, 1)
    lines      = StyledLine[]

    for (i, line) in enumerate(source)
        pieces = if overflow === :wrap
            _wrap(line, text_width)
        elseif overflow === :ellipsis
            StyledLine[_crop(line, text_width; mark = _ellipsis(ctx))]
        else
            StyledLine[_crop(line, text_width)]
        end

        for (k, piece) in enumerate(pieces)
            if gutter == 0
                push!(lines, piece)
                continue
            end

            # Only the first piece of a wrapped line shows the number.
            number = k == 1 ? lpad(i, gutter - 2) : _spaces(gutter - 2)
            push!(lines, _concat(_apply_face(number, sty.line_number), "  ", piece))
        end
    end

    # The background must cover a rectangle; hence, it is applied after the padding.
    block_width = min(maximum(textwidth, lines), max(width, 0))
    fitted = StyledLine[
        _apply_face(_fit(l, block_width, :l), sty.background) for l in lines
    ]

    return RenderedBlock(fitted, block_width, Val(:trusted))
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _code__lines(el::Code, fmt::CodeFormat) -> Vector{StyledLine}

Return the lines of the code element `el`, highlighted if the language is supported, with
tabs expanded according to the resolved format `fmt`.
"""
function _code__lines(el::Code, fmt::CodeFormat)
    source =
        el.language == "julia" ? JuliaSyntaxHighlighting.highlight(el.content) : el.content
    return _split_lines(source; tab_width = fmt.tab_width)
end

"""
    _code__gutter_width(nlines::Int, fmt::CodeFormat) -> Int

Return the width of the line-number gutter of a code block with `nlines` lines for the
resolved format `fmt`, including the two spaces that separate it from the code.
"""
function _code__gutter_width(nlines::Int, fmt::CodeFormat)
    return fmt.line_numbers ? ndigits(nlines) + 2 : 0
end
