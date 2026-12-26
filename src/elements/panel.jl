## Description #############################################################################
#
# Panel element: a border, with optional title and subtitle, around another element.
#
############################################################################################

public Panel, PanelFormat, PanelStyle
public panel_format__rounded, panel_format__single, panel_format__double
public panel_format__thick, panel_format__ascii, panel_format__borderless

"""
    struct PanelFormat

Shapes of a [`Panel`](@ref). Unset fields are taken from the theme.

    PanelFormat(; kwargs...) -> PanelFormat

# Keywords

- `border::Union{Nothing, Symbol}`: Border shape: `:rounded`, `:single`, `:double`,
    `:thick`, `:ascii`, or `:none`.
    (**Default**: `nothing`)
- `title_alignment::Union{Nothing, Symbol}`: Position of the title in the top border: `:l`,
    `:c`, or `:r`.
    (**Default**: `nothing`)
- `subtitle_alignment::Union{Nothing, Symbol}`: Position of the subtitle in the bottom
    border: `:l`, `:c`, or `:r`.
    (**Default**: `nothing`)
- `inner_padding::Union{Nothing, Insets, NamedTuple}`: Space between the border and the
    content. The padding of the layout, in contrast, is outside the border.
    (**Default**: `nothing`)
"""
struct PanelFormat
    border::Union{Nothing, Symbol}
    title_alignment::Union{Nothing, Symbol}
    subtitle_alignment::Union{Nothing, Symbol}
    inner_padding::Union{Nothing, Insets}

    # == Constructors ======================================================================

    function PanelFormat(border, title_alignment, subtitle_alignment, inner_padding)
        _check_symbol(:border, border, _BORDER_SHAPES)
        _check_symbol(:title_alignment, title_alignment, _HORIZONTAL_ALIGNMENTS)
        _check_symbol(:subtitle_alignment, subtitle_alignment, _HORIZONTAL_ALIGNMENTS)

        return new(
            border,
            title_alignment,
            subtitle_alignment,
            isnothing(inner_padding) ? nothing : _insets(inner_padding),
        )
    end
end

function PanelFormat(;
    border = nothing,
    title_alignment = nothing,
    subtitle_alignment = nothing,
    inner_padding = nothing,
)
    return PanelFormat(border, title_alignment, subtitle_alignment, inner_padding)
end

"""
    struct PanelStyle

Faces of a [`Panel`](@ref). Unset fields are taken from the theme.

    PanelStyle(; kwargs...) -> PanelStyle

# Keywords

- `border::Union{Nothing, Face}`: Face of the border.
    (**Default**: `nothing`)
- `title::Union{Nothing, Face}`: Face of the title.
    (**Default**: `nothing`)
- `subtitle::Union{Nothing, Face}`: Face of the subtitle.
    (**Default**: `nothing`)
- `background::Union{Nothing, Face}`: Face applied beneath the whole panel, border and
    inner padding included, typically with only a background color.
    (**Default**: `nothing`)
"""
@kwdef struct PanelStyle
    border::Union{Nothing, Face} = nothing
    title::Union{Nothing, Face} = nothing
    subtitle::Union{Nothing, Face} = nothing
    background::Union{Nothing, Face} = nothing
end

"Panel format with rounded corners."
const panel_format__rounded = PanelFormat(; border = :rounded)

"Panel format with single lines."
const panel_format__single = PanelFormat(; border = :single)

"Panel format with double lines."
const panel_format__double = PanelFormat(; border = :double)

"Panel format with thick lines."
const panel_format__thick = PanelFormat(; border = :thick)

"Panel format that uses only ASCII characters."
const panel_format__ascii = PanelFormat(; border = :ascii)

"Panel format without border."
const panel_format__borderless = PanelFormat(; border = :none)

function default_element_theme(::Type{PanelFormat})
    return PanelFormat(;
        border             = :rounded,
        title_alignment    = :l,
        subtitle_alignment = :r,
        inner_padding      = Insets(; left = 1, right = 1),
    )
end

function default_element_theme(::Type{PanelStyle})
    return PanelStyle(;
        border   = _face(; foreground = :bright_black),
        title    = _face(; weight = :bold),
        subtitle = _face(; foreground = :bright_black),
    )
end

ascii_element_theme(::Type{PanelFormat}) = panel_format__ascii

"""
    struct Panel <: AbstractElement

Element that draws a border around another element. It is the only element that draws
borders.

    Panel(content; kwargs...) -> Panel

Create a panel around `content`, which is converted with [`element`](@ref). The panel
shrinks to its content by default; the alignment fields of its layout place the content
inside the border when the panel is larger.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | One element.                                                   |
| `layout`  | Width `Fit()`; overflow `:crop`.                               |
| `format`  | [`PanelFormat`](@ref).                                         |
| `style`   | [`PanelStyle`](@ref).                                          |

# Keywords

- `title::Union{Nothing, AbstractString}`: Text embedded in the top border.
    (**Default**: `nothing`)
- `subtitle::Union{Nothing, AbstractString}`: Text embedded in the bottom border.
    (**Default**: `nothing`)
- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, PanelFormat}`: Shapes. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::PanelStyle`: Faces.
    (**Default**: `PanelStyle()`)
- Any field of [`Layout`](@ref) or [`PanelFormat`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
Panel("Hello"; width = Fixed(40), border = :double, title = "Greeting")
```
"""
struct Panel <: AbstractElement
    content::AbstractElement
    layout::Layout
    format::PanelFormat
    style::PanelStyle
    title::Union{Nothing, StyledLine}
    subtitle::Union{Nothing, StyledLine}
end

function Panel(
    @nospecialize(content);
    title::Union{Nothing, AbstractString} = nothing,
    subtitle::Union{Nothing, AbstractString} = nothing,
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, PanelFormat} = nothing,
    style::PanelStyle = PanelStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(PanelFormat, layout, format, kwargs)

    return Panel(
        element(content),
        lowered_layout,
        lowered_format,
        style,
        isnothing(title) ? nothing : _styled(title),
        isnothing(subtitle) ? nothing : _styled(subtitle),
    )
end

function measure_content(el::Panel, ctx::RenderContext)
    fmt   = themed_format(el, ctx)
    extra = _panel__horizontal_extra(fmt)
    m     = measure(el.content, ctx)

    # A bordered panel should be wide enough to show its titles when it is not limited.
    titles = 0

    if fmt.border !== :none
        for t in (el.title, el.subtitle)
            isnothing(t) || (titles = max(titles, textwidth(t) + 6))
        end
    end

    return Measurement(m.minimum + extra, max(m.maximum + extra, titles))
end

function render_content(
    el::Panel, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    fmt      = themed_format(el, ctx)
    sty      = themed_style(el, ctx)
    ipad     = fmt.inner_padding::Insets
    bordered = fmt.border !== :none
    b        = bordered ? 1 : 0

    # Render the content in the space left by the border and the inner padding.
    inner_width  = max(width - _panel__horizontal_extra(fmt), 0)
    inner_height = if isnothing(height)
        nothing
    else
        max(height - 2b - ipad.top - ipad.bottom, 0)
    end

    block = render(el.content, ctx, inner_width; height = inner_height)
    block = _align_block(block, inner_width, el.layout.alignment)

    if !isnothing(inner_height)
        block = _valign_block(block, inner_height, el.layout.vertical_alignment)
    end

    block = _inset_block(block, ipad)

    bordered || return _background_block(block, sty.background)

    # Draw the border around the content.
    chars = _BORDERS[fmt.border]
    span  = block.width
    mark  = _ellipsis(ctx)
    side  = _apply_face(string(chars.v), sty.border)
    lines = StyledLine[]

    push!(
        lines,
        _concat(
            _apply_face(string(chars.tl), sty.border),
            _titled_line(
                el.title, span, chars.h, fmt.title_alignment, sty.border, sty.title, mark
            ),
            _apply_face(string(chars.tr), sty.border),
        ),
    )

    for l in block.lines
        push!(lines, _concat(side, l, side))
    end

    push!(
        lines,
        _concat(
            _apply_face(string(chars.bl), sty.border),
            _titled_line(
                el.subtitle,
                span,
                chars.h,
                fmt.subtitle_alignment,
                sty.border,
                sty.subtitle,
                mark,
            ),
            _apply_face(string(chars.br), sty.border),
        ),
    )

    return _background_block(RenderedBlock(lines, span + 2), sty.background)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _panel__horizontal_extra(fmt::PanelFormat) -> Int

Return the number of columns that a panel with the resolved format `fmt` adds around its
content: border plus inner padding.
"""
function _panel__horizontal_extra(fmt::PanelFormat)
    ipad = fmt.inner_padding::Insets
    return (fmt.border === :none ? 0 : 2) + ipad.left + ipad.right
end
