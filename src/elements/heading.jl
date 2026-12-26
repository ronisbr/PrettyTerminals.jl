## Description #############################################################################
#
# Heading element: the title of a section, with an optional bar, underline, or rule.
#
############################################################################################

public Heading, HeadingFormat, HeadingStyle

# Valid shapes of the lines of a heading.
const _HEADING_LINES = (:none, _LINE_SHAPES...)

# Characters of the line under a heading, with their ASCII counterparts.
const _HEADING_UNDERLINES = (
    single = ('─', '-'), double = ('═', '='), thick = ('━', '='), ascii = ('-', '-')
)

"""
    struct HeadingFormat

Shapes of a [`Heading`](@ref). Unset fields are taken from the theme.

    HeadingFormat(; kwargs...) -> HeadingFormat

# Keywords

- `bar::Union{Nothing, String}`: Text drawn to the left of every line of the heading,
    followed by one space. An empty string means no bar. Without Unicode, a bar that is
    not ASCII is drawn as `#` if it is a full block and as `|` otherwise.
    (**Default**: `nothing`)
- `underline::Union{Nothing, Symbol}`: Line drawn under the heading, as wide as its text:
    `:none`, `:single`, `:double`, `:thick`, or `:ascii`. Without Unicode, the line is
    drawn with `=` or `-`.
    (**Default**: `nothing`)
- `rule::Union{Nothing, Symbol}`: Line of the rule in which the heading is embedded:
    `:none`, `:single`, `:double`, `:thick`, or `:ascii`. With a value other than `:none`,
    the heading is a [`Rule`](@ref) that has the heading as its title, and the bar and the
    underline are not drawn.
    (**Default**: `nothing`)
- `inner_padding::Union{Nothing, Insets, NamedTuple}`: Space around the heading that
    belongs to it; hence, it is covered by the background of the style, unlike the padding
    of the layout.
    (**Default**: `nothing`)
"""
struct HeadingFormat
    bar::Union{Nothing, String}
    underline::Union{Nothing, Symbol}
    rule::Union{Nothing, Symbol}
    inner_padding::Union{Nothing, Insets}

    # == Constructors ======================================================================

    function HeadingFormat(bar, underline, rule, inner_padding)
        _check_symbol(:underline, underline, _HEADING_LINES)
        _check_symbol(:rule, rule, _HEADING_LINES)

        return new(
            isnothing(bar) ? nothing : String(bar),
            underline,
            rule,
            isnothing(inner_padding) ? nothing : _insets(inner_padding),
        )
    end
end

function HeadingFormat(;
    bar = nothing, underline = nothing, rule = nothing, inner_padding = nothing
)
    return HeadingFormat(bar, underline, rule, inner_padding)
end

"""
    struct HeadingStyle

Faces of a [`Heading`](@ref). Unset fields are taken from the theme.

    HeadingStyle(; kwargs...) -> HeadingStyle

# Keywords

- `text::Union{Nothing, Face}`: Face of the text of the heading.
    (**Default**: `nothing`)
- `bar::Union{Nothing, Face}`: Face of the bar. If no face is set by the element or by a
    theme, the face of the text is used.
    (**Default**: `nothing`)
- `line::Union{Nothing, Face}`: Face of the underline or of the line of the rule. If no
    face is set by the element or by a theme, the underline uses the face of the text, and
    the rule uses the face of the lines of the [`Rule`](@ref)s.
    (**Default**: `nothing`)
- `background::Union{Nothing, Face}`: Face applied beneath the whole heading, inner
    padding included, up to the width of the element. With the width `Fill()`, the heading
    is a band that crosses the available space.
    (**Default**: `nothing`)
"""
@kwdef struct HeadingStyle
    text::Union{Nothing, Face}       = nothing
    bar::Union{Nothing, Face}        = nothing
    line::Union{Nothing, Face}       = nothing
    background::Union{Nothing, Face} = nothing
end

function default_element_theme(::Type{HeadingFormat})
    return HeadingFormat(;
        bar = "", underline = :none, rule = :none, inner_padding = Insets()
    )
end

default_element_theme(::Type{HeadingStyle}) = HeadingStyle(; text = _face(; weight = :bold))

"""
    struct Heading <: AbstractElement

Element that shows the title of a section. It can have a bar to its left, a line under it,
be embedded in a rule, or be a band with a background.

    Heading(text::AbstractString; kwargs...) -> Heading

Create a heading with the `text`, which can be a styled string.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | The text.                                                      |
| `layout`  | Width `Fit()`, or `Fill(1)` if `rule` is set; overflow `:wrap`.|
| `format`  | [`HeadingFormat`](@ref).                                       |
| `style`   | [`HeadingStyle`](@ref).                                        |

The width is `Fill(1)` only if the element itself sets `rule`. If the rule comes from a
theme, pass `width = Fill()`.

# Keywords

- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, HeadingFormat}`: Shapes. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::HeadingStyle`: Faces.
    (**Default**: `HeadingStyle()`)
- Any field of [`Layout`](@ref) or [`HeadingFormat`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
Heading("Orbit"; bar = "█")
Heading("Orbit"; underline = :double)
Heading("Orbit"; rule = :thick)

band = HeadingStyle(; background = Face(; background = :blue))
Heading("Orbit"; width = Fill(), inner_padding = (; left = 2), style = band)
```
"""
struct Heading <: AbstractElement
    content::StyledLine
    layout::Layout
    format::HeadingFormat
    style::HeadingStyle
end

function Heading(
    text::AbstractString;
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, HeadingFormat} = nothing,
    style::HeadingStyle = HeadingStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(HeadingFormat, layout, format, kwargs)
    return Heading(_styled(text), lowered_layout, lowered_format, style)
end

function default_width(el::Heading)
    rule = el.format.rule
    return (isnothing(rule) || rule === :none) ? Fit() : Fill(1)
end

default_overflow(::Heading) = :wrap

function measure_content(el::Heading, ctx::RenderContext)
    fmt  = themed_format(el, ctx)
    ipad = fmt.inner_padding::Insets
    side = ipad.left + ipad.right

    fmt.rule !== :none && return Measurement(1 + side, textwidth(el.content) + 4 + side)

    text  = measure(TextBlock(el.content), ctx)
    extra = _heading__bar_width(fmt.bar) + side

    return Measurement(text.minimum + extra, text.maximum + extra)
end

function render_content(
    el::Heading, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    fmt   = themed_format(el, ctx)
    sty   = themed_style(el, ctx)
    ipad  = fmt.inner_padding::Insets
    inner = max(width - ipad.left - ipad.right, 1)
    block = _heading__content(el, fmt, sty, ctx, inner)

    # A background covers the whole width of the element; hence, the heading is placed
    # inside it here, according to the alignment of the layout, before the inner padding
    # is added. The generic renderer has nothing left to align afterward.
    if !isnothing(sty.background)
        block = _align_block(block, inner, el.layout.alignment)
    end

    return _background_block(_inset_block(block, ipad), sty.background)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _heading__content(el::Heading, fmt::HeadingFormat, sty::HeadingStyle, ctx::RenderContext, width::Int) -> RenderedBlock

Render the heading `el` without its inner padding and its background, using the resolved
format `fmt` and style `sty`, in at most `width` columns.
"""
function _heading__content(
    el::Heading, fmt::HeadingFormat, sty::HeadingStyle, ctx::RenderContext, width::Int
)
    # A heading in a rule is the title of that rule.
    if fmt.rule !== :none
        rule = Rule(
            el.content;
            line  = fmt.rule,
            style = RuleStyle(; title = sty.text, line = sty.line),
            width = Fill(),
        )

        return render(rule, ctx, width)
    end

    bar   = _heading__bar(fmt.bar, ctx.unicode)
    extra = _heading__bar_width(bar)
    text  = TextBlock(_apply_face(el.content, sty.text))
    block = render(text, ctx, max(width - extra, 1))
    lines = block.lines
    span  = block.width + extra

    # The bar is drawn to the left of every line of the text.
    if extra > 0
        prefix = _apply_face(_styled(bar), something(sty.bar, Some(sty.text)))
        lines  = StyledLine[_concat(prefix, " ", l) for l in lines]
    end

    fmt.underline === :none && return RenderedBlock(lines, span)

    # The line has the width of the heading as rendered, which can be wrapped, and is filled
    # with spaces up to the width of the block.
    char = _HEADING_UNDERLINES[fmt.underline][ctx.unicode ? 1 : 2]
    n    = maximum(l -> textwidth(rstrip(String(l))), lines; init = 0)
    face = something(sty.line, Some(sty.text))
    line = _apply_face(_styled(string(char)^n * " "^(span - n)), face)

    return RenderedBlock(StyledLine[lines..., line], span)
end

"""
    _heading__bar(bar::String, unicode::Bool) -> String

Return the `bar` to draw. If `unicode` is `false`, a bar that is not ASCII is replaced by
`#` if it is a full block and by `|` otherwise.
"""
function _heading__bar(bar::String, unicode::Bool)
    (unicode || isascii(bar)) && return bar
    return bar == "█" ? "#" : "|"
end

"""
    _heading__bar_width(bar::String) -> Int

Return the number of columns taken by the `bar` and the space after it, which is 0 if
there is no bar.
"""
_heading__bar_width(bar::String) = isempty(bar) ? 0 : textwidth(bar) + 1
