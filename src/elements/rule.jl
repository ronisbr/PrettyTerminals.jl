## Description #############################################################################
#
# Rule element: a horizontal line with an optional title.
#
############################################################################################

public Rule, RuleFormat, RuleStyle
public rule_format__single, rule_format__double, rule_format__thick, rule_format__ascii

"""
    struct RuleFormat <: _ElementOptions

Shapes of a [`Rule`](@ref). Unset fields are taken from the theme.

    RuleFormat(; kwargs...) -> RuleFormat

# Keywords

- `line::Union{Nothing, Symbol}`: Line shape: `:single`, `:double`, `:thick`, or `:ascii`.
    (**Default**: `nothing`)
- `title_alignment::Union{Nothing, Symbol}`: Position of the title: `:l`, `:c`, or `:r`.
    (**Default**: `nothing`)
"""
@kwdef struct RuleFormat <: _ElementOptions
    line::Union{Nothing, Symbol}            = nothing
    title_alignment::Union{Nothing, Symbol} = nothing

    # == Constructors ======================================================================

    function RuleFormat(line, title_alignment)
        _check_symbol(:line, line, _LINE_SHAPES)
        _check_symbol(:title_alignment, title_alignment, _HORIZONTAL_ALIGNMENTS)
        return new(line, title_alignment)
    end
end

"""
    struct RuleStyle <: _ElementOptions

Faces of a [`Rule`](@ref). Unset fields are taken from the theme.

    RuleStyle(; kwargs...) -> RuleStyle

# Keywords

- `line::Union{Nothing, Face}`: Face of the line.
    (**Default**: `nothing`)
- `title::Union{Nothing, Face}`: Face of the title.
    (**Default**: `nothing`)
"""
@kwdef struct RuleStyle <: _ElementOptions
    line::Union{Nothing, Face}  = nothing
    title::Union{Nothing, Face} = nothing
end

"Rule format with a single line."
const rule_format__single = RuleFormat(; line = :single)

"Rule format with a double line."
const rule_format__double = RuleFormat(; line = :double)

"Rule format with a thick line."
const rule_format__thick = RuleFormat(; line = :thick)

"Rule format that uses only ASCII characters."
const rule_format__ascii = RuleFormat(; line = :ascii)

default_element_theme(::Type{RuleFormat}) =
    RuleFormat(; line = :single, title_alignment = :l)

function default_element_theme(::Type{RuleStyle})
    return RuleStyle(;
        line = _face(; foreground = :bright_black), title = _face(; weight = :bold)
    )
end

ascii_element_theme(::Type{RuleFormat}) = rule_format__ascii

"""
    struct Rule <: AbstractElement

Element that draws a horizontal line with an optional title.

    Rule([title::AbstractString]; kwargs...) -> Rule

Create a rule. If `title` is given, it is embedded in the line.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | The title or `nothing`.                                        |
| `layout`  | Width `Fill(1)`; overflow `:crop`.                             |
| `format`  | [`RuleFormat`](@ref).                                          |
| `style`   | [`RuleStyle`](@ref).                                           |

# Keywords

- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, RuleFormat}`: Shapes. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::RuleStyle`: Faces.
    (**Default**: `RuleStyle()`)
- Any field of [`Layout`](@ref) or [`RuleFormat`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
Rule("Orbit"; line = :double, title_alignment = :l)
```
"""
struct Rule <: AbstractElement
    content::Union{Nothing, StyledLine}
    layout::Layout
    format::RuleFormat
    style::RuleStyle
end

function Rule(
    title::Union{Nothing, AbstractString} = nothing;
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, RuleFormat} = nothing,
    style::RuleStyle = RuleStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(RuleFormat, layout, format, kwargs)
    content = isnothing(title) ? nothing : _styled(title)
    return Rule(content, lowered_layout, lowered_format, style)
end

default_width(::Rule) = Fill(1)

function measure_content(el::Rule, ctx::RenderContext)
    isnothing(el.content) && return Measurement(1, 1)
    return Measurement(1, textwidth(el.content) + 4)
end

function render_content(
    el::Rule, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    fmt  = themed_format(el, ctx)
    sty  = themed_style(el, ctx)
    fill = _BORDERS[fmt.line].h
    mark = _ellipsis(ctx)

    line = _titled_line(
        el.content, width, fill, fmt.title_alignment, sty.line, sty.title, mark
    )

    return RenderedBlock(StyledLine[line], max(width, 0))
end
