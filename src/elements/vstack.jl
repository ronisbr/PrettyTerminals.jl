## Description #############################################################################
#
# Vertical stack: a container that places its children on top of each other.
#
############################################################################################

public VStack, VStackFormat, VStackStyle, vstack_format__ascii

"""
    struct VStackFormat

Shapes of a [`VStack`](@ref). Unset fields are taken from the theme.

    VStackFormat(; kwargs...) -> VStackFormat

# Keywords

- `divider::Union{Nothing, Symbol}`: Horizontal line drawn between the children: `:none`,
    `:single`, `:double`, `:thick`, or `:ascii`. The line is centered in the gap, which is
    taken as at least one line.
    (**Default**: `nothing`)
- `cross_alignment::Union{Nothing, Symbol}`: Horizontal position of the children narrower
    than the stack: `:l`, `:c`, or `:r`.
    (**Default**: `nothing`)
"""
@kwdef struct VStackFormat
    divider::Union{Nothing, Symbol}         = nothing
    cross_alignment::Union{Nothing, Symbol} = nothing

    # == Constructors ======================================================================

    function VStackFormat(divider, cross_alignment)
        _check_symbol(:divider, divider, _DIVIDER_SHAPES)
        _check_symbol(:cross_alignment, cross_alignment, _HORIZONTAL_ALIGNMENTS)
        return new(divider, cross_alignment)
    end
end

"""
    struct VStackStyle

Faces of a [`VStack`](@ref). Unset fields are taken from the theme.

    VStackStyle(; kwargs...) -> VStackStyle

# Keywords

- `divider::Union{Nothing, Face}`: Face of the divider.
    (**Default**: `nothing`)
"""
@kwdef struct VStackStyle
    divider::Union{Nothing, Face} = nothing
end

"Vertical stack format that uses only ASCII characters."
const vstack_format__ascii = VStackFormat(; divider = :ascii)

default_element_theme(::Type{VStackFormat}) =
    VStackFormat(; divider = :none, cross_alignment = :l)
default_element_theme(::Type{VStackStyle}) =
    VStackStyle(; divider = _face(; foreground = :bright_black))
ascii_element_theme(::Type{VStackFormat}) = vstack_format__ascii

"""
    struct VStack <: AbstractElement

Container that places its children on top of each other.

    VStack(children...; kwargs...) -> VStack

Create a vertical stack. Each child is converted with [`element`](@ref) and receives the
inner width of the stack. When the stack has a definite height, the children whose layout
height is `Fill` share the leftover lines by weight.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | Vector of elements.                                            |
| `layout`  | Width `Fit()`; overflow `:crop`; `gap` in lines.               |
| `format`  | [`VStackFormat`](@ref).                                        |
| `style`   | [`VStackStyle`](@ref).                                         |

# Keywords

- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, VStackFormat}`: Shapes. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::VStackStyle`: Faces.
    (**Default**: `VStackStyle()`)
- Any field of [`Layout`](@ref) or [`VStackFormat`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
VStack(Rule("Orbit"), "Semi-major axis: 7000 km", Panel("Details"); width = Fill(1))
```
"""
struct VStack <: AbstractElement
    content::Vector{AbstractElement}
    layout::Layout
    format::VStackFormat
    style::VStackStyle

    # == Constructors ======================================================================

    # NOTE: This inner constructor replaces the default ones, which convert their
    # arguments and would therefore capture a call with exactly four children.
    function VStack(
        content::Vector{AbstractElement},
        layout::Layout,
        format::VStackFormat,
        style::VStackStyle,
    )
        return new(content, layout, format, style)
    end
end

function VStack(
    children...;
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, VStackFormat} = nothing,
    style::VStackStyle = VStackStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(VStackFormat, layout, format, kwargs)
    content = AbstractElement[element(c) for c in children]
    return VStack(content, lowered_layout, lowered_format, style)
end

function measure_content(el::VStack, ctx::RenderContext)
    lo = 0
    hi = 0

    for c in el.content
        m  = measure(c, ctx)
        lo = max(lo, m.minimum)
        hi = max(hi, m.maximum)
    end

    return Measurement(lo, hi)
end

function render_content(
    el::VStack, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    children = el.content
    n = length(children)
    n == 0 && return _blank_block(0, 0)

    fmt    = themed_format(el, ctx)
    sty    = themed_style(el, ctx)
    sep    = _stack__separator_size(_row_gap(el.layout), fmt.divider)
    blocks = Vector{RenderedBlock}(undef, n)
    fills  = Int[i for i in 1:n if children[i].layout.height isa Fill]

    if isnothing(height) || isempty(fills)
        for i in 1:n
            blocks[i] = render(children[i], ctx, width; height)
        end
    else
        # Render the children with a definite height first, then share the leftover lines
        # among those that fill.
        used = sep * (n - 1)

        for i in 1:n
            i in fills && continue
            blocks[i] = render(children[i], ctx, width; height)
            used += _block_height(blocks[i])
        end

        weights = Int[children[i].layout.height.weight for i in fills]
        shares  = _split_by_weight(max(height - used, 0), weights)

        for (k, i) in enumerate(fills)
            blocks[i] = render(children[i], ctx, width; height = shares[k])
        end
    end

    # Make the blocks equally wide and stack them.
    block_width = maximum(b -> b.width, blocks)

    for i in 1:n
        blocks[i] = _align_block(blocks[i], block_width, fmt.cross_alignment)
    end

    separator = StyledLine[_styled(_spaces(block_width)) for _ in 1:sep]

    if sep > 0 && fmt.divider !== :none
        line = string(_BORDERS[fmt.divider].h)^block_width
        separator[(sep - 1) ÷ 2 + 1] = _apply_face(line, sty.divider)
    end

    return _vcat_blocks(blocks, separator)
end
