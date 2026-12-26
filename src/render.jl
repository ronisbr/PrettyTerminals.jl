## Description #############################################################################
#
# Generic measuring and rendering. This is the only place where `Layout` is applied; hence,
# sizing, padding, margin, alignment, and overflow behave identically for every element.
#
############################################################################################

public measure, render, measure_content, render_content
public default_width, default_height, default_overflow

"""
    measure_content(el::AbstractElement, ctx::RenderContext) -> Measurement

Return the range of widths in which the content area of the element `el` can be rendered.

# Implementation

Every element type must implement this method. Only the content area is considered:
padding, margin, and the size limits of the layout are added by [`measure`](@ref).
Containers call [`measure`](@ref) on their children.
"""
function measure_content end

"""
    render_content(el::AbstractElement, ctx::RenderContext, width::Int, height::Union{Nothing, Int}) -> RenderedBlock

Render the content area of the element `el` in at most `width` columns.

# Implementation

Every element type must implement this method. The returned block may be narrower than
`width`, in which case [`render`](@ref) places it according to the layout alignment;
elements that stretch, such as a rule, return a block exactly `width` wide. `height` is
`nothing` when the content may have any height; otherwise it is the height of the content
area, which elements with borders use to stretch. The generic code pads or crops the block
to that height, so most elements can ignore it. Containers call [`render`](@ref) on their
children.
"""
function render_content end

"""
    default_width(el::AbstractElement) -> AbstractSize

Return the width used by the element `el` when its layout does not set one.

# Implementation

The fallback is `Fit()`. Elements that should take the whole width by default, such as a
rule, add a method returning `Fill(1)`.
"""
default_width(::AbstractElement) = Fit()

"""
    default_height(el::AbstractElement) -> AbstractSize

Return the height used by the element `el` when its layout does not set one.

# Implementation

The fallback is `Fit()`. Elements that are panes with a fixed number of lines add a method
returning `Fixed(n)`.
"""
default_height(::AbstractElement) = Fit()

"""
    default_overflow(el::AbstractElement) -> Symbol

Return the overflow rule (`:wrap`, `:crop`, or `:ellipsis`) used by the element `el` when
its layout does not set one.

# Implementation

The fallback is `:crop`. Elements showing prose add a method returning `:wrap`.
"""
default_overflow(::AbstractElement) = :crop

"""
    measure(el::AbstractElement, ctx::RenderContext) -> Measurement

Return the range of widths that the element `el` can occupy, including its padding and
margin and respecting the size limits of its layout.
"""
function measure(@nospecialize(el::AbstractElement), ctx::RenderContext)
    # NOTE: `@nospecialize` avoids compiling this function for every element type, which
    # favors latency over throughput.
    lay   = el.layout::Layout
    hpad  = lay.padding.left + lay.padding.right
    hmar  = lay.margin.left + lay.margin.right
    width = something(lay.width, default_width(el))

    if width isa Fixed
        return Measurement(width.value + hmar, width.value + hmar)
    end

    m  = measure_content(el, ctx)::Measurement
    lo = clamp(m.minimum + hpad, lay.min_width, lay.max_width)
    hi = clamp(m.maximum + hpad, lay.min_width, lay.max_width)

    return Measurement(lo + hmar, hi + hmar)
end

"""
    render(el::AbstractElement, ctx::RenderContext, available_width::Int; kwargs...) -> RenderedBlock

Render the element `el` in at most `available_width` columns. The result is a rectangle:
every line has the same display width, which never exceeds `available_width`.

# Keywords

- `height::Union{Nothing, Int}`: Definite height offered by the parent. It is used only by
    elements whose layout height is `Fill` or `Fraction`.
    (**Default**: `nothing`)
- `exact::Bool`: If `true`, the box takes the whole available width regardless of the
    layout width, but still within the width limits of the layout. Containers use it after
    they have distributed the width themselves.
    (**Default**: `false`)

# Extended help

The steps are: resolve the box width from the layout width, the measurement, the limits,
and the available width; subtract margin and padding; call [`render_content`](@ref); apply
overflow, alignment, padding, and margin.
"""
function render(
    @nospecialize(el::AbstractElement),
    ctx::RenderContext,
    available_width::Int;
    height::Union{Nothing, Int} = nothing,
    exact::Bool = false,
)
    # NOTE: `@nospecialize` avoids compiling this function for every element type, which
    # favors latency over throughput.
    lay  = el.layout::Layout
    pad  = lay.padding
    mar  = lay.margin
    hpad = pad.left + pad.right
    vpad = pad.top + pad.bottom
    hmar = mar.left + mar.right
    vmar = mar.top + mar.bottom

    # == Box Width =========================================================================

    available = max(available_width - hmar, 0)
    width     = something(lay.width, default_width(el))

    if exact || width isa Fill
        box_width = available
    elseif width isa Fixed
        box_width = width.value
    elseif width isa Fit
        box_width = (measure_content(el, ctx)::Measurement).maximum + hpad
    else
        box_width = floor(Int, (width::Fraction).value * available)
    end

    box_width = min(clamp(box_width, lay.min_width, lay.max_width), available)

    content_width = max(box_width - hpad, 0)

    # == Box Height ========================================================================

    height_size = something(lay.height, default_height(el))
    box_height  = nothing

    if height_size isa Fixed
        box_height = height_size.value
    elseif !isnothing(height) && height_size isa Fill
        box_height = max(height - vmar, 0)
    elseif !isnothing(height) && height_size isa Fraction
        box_height = floor(Int, height_size.value * max(height - vmar, 0))
    end

    if !isnothing(box_height)
        box_height = clamp(box_height, lay.min_height, lay.max_height)
    end

    content_height = isnothing(box_height) ? nothing : max(box_height - vpad, 0)

    # == Content ===========================================================================

    block = render_content(el, ctx, content_width, content_height)::RenderedBlock

    # Apply the overflow rule to whatever does not fit, then the alignment.
    overflow = something(lay.overflow, default_overflow(el))
    block    = _render__limit_width(block, content_width, overflow, ctx)
    block    = _align_block(block, content_width, lay.alignment)

    if isnothing(content_height)
        natural        = _block_height(block) + vpad
        content_height = max(clamp(natural, lay.min_height, lay.max_height) - vpad, 0)
    end

    block = _valign_block(block, content_height, lay.vertical_alignment)

    # == Padding and Margin ================================================================

    block = _inset_block(block, pad)
    block = _inset_block(block, mar)

    # Padding and margin larger than the available width must not break the rectangle.
    block.width > available_width && (block = _align_block(block, available_width, :l))

    return block
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _render__limit_width(block::RenderedBlock, width::Int, overflow::Symbol, ctx::RenderContext) -> RenderedBlock

Cut the lines of `block` that are wider than `width`. If `overflow` is `:ellipsis`, the cut
lines end with the continuation mark of the context `ctx`.
"""
function _render__limit_width(
    block::RenderedBlock, width::Int, overflow::Symbol, ctx::RenderContext
)
    block.width <= width && return block

    mark = overflow === :ellipsis ? _ellipsis(ctx) : ""

    lines = StyledLine[
        _fit(_crop(_rstrip_unstyled(l), width; mark), width, :l) for l in block.lines
    ]

    return RenderedBlock(lines, width, Val(:trusted))
end

"""
    _overflow(el::AbstractElement) -> Symbol

Return the overflow rule in effect for the element `el`.
"""
_overflow(el::AbstractElement) = something(el.layout.overflow, default_overflow(el))
