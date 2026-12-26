## Description #############################################################################
#
# Code shared by the stacks and the grid.
#
############################################################################################

# Valid divider shapes of the containers.
const _DIVIDER_SHAPES = (:none, _LINE_SHAPES...)

# Blocks of the children of a container, keyed by the index of the child and by the width and
# the height with which it was rendered.
const _ChildBlocks = Dict{Tuple{Int, Int, Union{Nothing, Int}}, RenderedBlock}

"""
    _stack__separator_size(gap::Int, divider::Symbol) -> Int

Return the number of cells between two children of a stack with the given `gap` and
`divider` shape. A divider needs at least one cell.
"""
_stack__separator_size(gap::Int, divider::Symbol) = divider === :none ? gap : max(gap, 1)

"""
    _stack__fills_height(el::AbstractElement) -> Bool

Return whether the height of the element `el` depends on the height of its container.
"""
_stack__fills_height(@nospecialize(el::AbstractElement)) =
    el.layout.height isa Union{Fill, Fraction}

"""
    _stack__render_child(children::AbstractArray{AbstractElement}, i::Int, ctx::RenderContext, width::Int; kwargs...) -> RenderedBlock

Render the element `i` of the `children` of a container in `width` columns. The keywords are
those of [`render`](@ref).

A child that fills the height is rendered twice: to find the height of the container, and to
fill it. The same happens inside the child, so that the time would double at each level of
nesting. Hence, the blocks of these children are kept in the context `ctx`.
"""
function _stack__render_child(
    children::AbstractArray{AbstractElement},
    i::Int,
    ctx::RenderContext,
    width::Int;
    height::Union{Nothing, Int} = nothing,
    exact::Bool = false,
)
    child = children[i]
    _stack__fills_height(child) || return render(child, ctx, width; height, exact)

    blocks = get!(_ChildBlocks, ctx._cache, children)::_ChildBlocks

    return get!(blocks, (i, width, height)) do
        return render(child, ctx, width; height, exact)
    end
end
