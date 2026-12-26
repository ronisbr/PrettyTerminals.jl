## Description #############################################################################
#
# Horizontal stack: a container that places its children side by side.
#
############################################################################################

public HStack, HStackFormat, HStackStyle, hstack_format__ascii

"""
    struct HStackFormat <: _ElementOptions

Shapes of an [`HStack`](@ref). Unset fields are taken from the theme.

    HStackFormat(; kwargs...) -> HStackFormat

# Keywords

- `divider::Union{Nothing, Symbol}`: Vertical line drawn between the children: `:none`,
    `:single`, `:double`, `:thick`, or `:ascii`. The line is centered in the gap, which is
    taken as at least one column.
    (**Default**: `nothing`)
- `cross_alignment::Union{Nothing, Symbol}`: Vertical position of the children shorter
    than the stack: `:t`, `:m`, or `:b`.
    (**Default**: `nothing`)
"""
@kwdef struct HStackFormat <: _ElementOptions
    divider::Union{Nothing, Symbol}         = nothing
    cross_alignment::Union{Nothing, Symbol} = nothing

    # == Constructors ======================================================================

    function HStackFormat(divider, cross_alignment)
        _check_symbol(:divider, divider, _DIVIDER_SHAPES)
        _check_symbol(:cross_alignment, cross_alignment, _VERTICAL_ALIGNMENTS)
        return new(divider, cross_alignment)
    end
end

"""
    struct HStackStyle <: _ElementOptions

Faces of an [`HStack`](@ref). Unset fields are taken from the theme.

    HStackStyle(; kwargs...) -> HStackStyle

# Keywords

- `divider::Union{Nothing, Face}`: Face of the divider.
    (**Default**: `nothing`)
"""
@kwdef struct HStackStyle <: _ElementOptions
    divider::Union{Nothing, Face} = nothing
end

"Horizontal stack format that uses only ASCII characters."
const hstack_format__ascii = HStackFormat(; divider = :ascii)

default_element_theme(::Type{HStackFormat}) =
    HStackFormat(; divider = :none, cross_alignment = :t)
default_element_theme(::Type{HStackStyle}) =
    HStackStyle(; divider = _face(; foreground = :bright_black))
ascii_element_theme(::Type{HStackFormat}) = hstack_format__ascii

"""
    struct HStack <: AbstractElement

Container that places its children side by side.

    HStack(children...; kwargs...) -> HStack

Create a horizontal stack. Each child is converted with [`element`](@ref). The inner width
is distributed among the children according to their layout widths (`Fixed`, `Fit`,
`Fill`, `Fraction`), and the children are made equally tall. A child whose layout height
is `Fill` is stretched to the height of the tallest child.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | Vector of elements.                                            |
| `layout`  | Width `Fit()`; overflow `:crop`; `gap` in columns.             |
| `format`  | [`HStackFormat`](@ref).                                        |
| `style`   | [`HStackStyle`](@ref).                                         |

# Keywords

- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, HStackFormat}`: Shapes. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::HStackStyle`: Faces.
    (**Default**: `HStackStyle()`)
- Any field of [`Layout`](@ref) or [`HStackFormat`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
HStack(Panel("Left"; width = Fill(1)), Panel("Right"; width = Fill(2)); gap = 2)
```
"""
struct HStack <: AbstractElement
    content::Vector{AbstractElement}
    layout::Layout
    format::HStackFormat
    style::HStackStyle

    # == Constructors ======================================================================

    # NOTE: This inner constructor replaces the default ones, which convert their
    # arguments and would therefore capture a call with exactly four children.
    function HStack(
        content::Vector{AbstractElement},
        layout::Layout,
        format::HStackFormat,
        style::HStackStyle,
    )
        return new(content, layout, format, style)
    end
end

function HStack(
    @nospecialize(children...);
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, HStackFormat} = nothing,
    style::HStackStyle = HStackStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(HStackFormat, layout, format, kwargs)
    return HStack(_elements(children), lowered_layout, lowered_format, style)
end

function measure_content(el::HStack, ctx::RenderContext)
    children = el.content
    isempty(children) && return Measurement(0, 0)

    fmt = themed_format(el, ctx)
    gap = _stack__separator_size(_column_gap(el.layout), fmt.divider)
    sep = gap * (length(children) - 1)
    lo  = sep
    hi  = sep

    for c in children
        m = measure(c, ctx)
        lo += m.minimum
        hi += m.maximum
    end

    return Measurement(lo, hi)
end

function render_content(
    el::HStack, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    children = el.content
    n = length(children)
    n == 0 && return _blank_block(0, 0)

    fmt = themed_format(el, ctx)
    sty = themed_style(el, ctx)
    sep = _stack__separator_size(_column_gap(el.layout), fmt.divider)

    # Distribute the width among the children.
    sizes  = AbstractSize[something(c.layout.width, default_width(c)) for c in children]
    ms     = Measurement[measure(c, ctx) for c in children]
    widths = _solve_sizes(sizes, ms, width - sep * (n - 1))

    # Render the children, then stretch those that fill the height of the stack.
    blocks = RenderedBlock[
        _stack__render_child(children, i, ctx, widths[i]; height, exact = true) for i in 1:n
    ]

    total_height = something(height, maximum(_block_height, blocks))

    if isnothing(height)
        for i in 1:n
            _stack__fills_height(children[i]) || continue
            blocks[i] = _stack__render_child(
                children, i, ctx, widths[i]; height = total_height, exact = true
            )
        end
    end

    for i in 1:n
        block     = _align_block(blocks[i], widths[i], :l)
        blocks[i] = _valign_block(block, total_height, fmt.cross_alignment)
    end

    # Build the separator, which may contain a divider centered in the gap.
    separator = StyledLine[]

    if sep > 0
        line = _styled(_spaces(sep))

        if fmt.divider !== :none
            left = (sep - 1) ÷ 2
            line = _concat(
                _spaces(left),
                _apply_face(string(_BORDERS[fmt.divider].v), sty.divider),
                _spaces(sep - 1 - left),
            )
        end

        separator = StyledLine[line for _ in 1:total_height]
    end

    return _hcat_blocks(blocks, separator)
end
