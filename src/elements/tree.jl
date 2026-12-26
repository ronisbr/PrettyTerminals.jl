## Description #############################################################################
#
# Tree element: hierarchical data drawn with guide lines.
#
############################################################################################

public Tree, TreeNode, TreeFormat, TreeStyle
public tree_format__single, tree_format__rounded, tree_format__thick, tree_format__double
public tree_format__ascii

# Characters of each guide set: branch to a child, branch to the last child, vertical
# continuation, and horizontal line.
#! format: off
const _TREE_GUIDES = (
    single  = (branch = '├', last = '└', v = '│', h = '─'),
    rounded = (branch = '├', last = '╰', v = '│', h = '─'),
    thick   = (branch = '┣', last = '┗', v = '┃', h = '━'),
    double  = (branch = '╠', last = '╚', v = '║', h = '═'),
    ascii   = (branch = '+', last = '`', v = '|', h = '-'),
)
#! format: on

"""
    struct TreeNode

Node of the data shown by a [`Tree`](@ref).

    TreeNode(label, children = []) -> TreeNode

Create a node. `label` is converted with [`element`](@ref), so it can be a string or any
element. Each entry of `children` is a `TreeNode` or a label, which becomes a leaf.

# Fields

- `label::AbstractElement`: What is shown for the node.
- `children::Vector{TreeNode}`: Child nodes.

# Extended help

## Examples

```julia
TreeNode("src", [TreeNode("text", ["wrap.jl"]), "types.jl"])
```
"""
struct TreeNode
    label::AbstractElement
    children::Vector{TreeNode}

    # == Constructors ======================================================================

    function TreeNode(@nospecialize(label), @nospecialize(children = ()))
        nodes = TreeNode[]

        for c in children
            push!(nodes, c isa TreeNode ? c : TreeNode(c))
        end

        return new(element(label), nodes)
    end
end

function Base.show(io::IO, node::TreeNode)
    print(io, "TreeNode(")
    show(io, node.label)
    n = length(node.children)
    n > 0 && print(io, ", ", n, n == 1 ? " child" : " children")
    print(io, ")")
    return nothing
end

"""
    struct TreeFormat

Shapes of a [`Tree`](@ref). Unset fields are taken from the theme.

    TreeFormat(; kwargs...) -> TreeFormat

# Keywords

- `guides::Union{Nothing, Symbol}`: Guide characters: `:single`, `:rounded`, `:thick`,
    `:double`, or `:ascii`.
    (**Default**: `nothing`)
- `indent::Union{Nothing, Int}`: Number of columns added per level, at least 2.
    (**Default**: `nothing`)
"""
@kwdef struct TreeFormat
    guides::Union{Nothing, Symbol} = nothing
    indent::Union{Nothing, Int}    = nothing

    # == Constructors ======================================================================

    function TreeFormat(guides, indent)
        _check_symbol(:guides, guides, keys(_TREE_GUIDES))
        !isnothing(indent) &&
            indent < 2 &&
            throw(ArgumentError("The tree indent must be at least 2."))
        return new(guides, indent)
    end
end

"""
    struct TreeStyle

Faces of a [`Tree`](@ref). Unset fields are taken from the theme.

    TreeStyle(; kwargs...) -> TreeStyle

# Keywords

- `guide::Union{Nothing, Face}`: Face of the guide lines.
    (**Default**: `nothing`)
- `label::Union{Nothing, Face}`: Face of the labels, applied beneath their own styling.
    (**Default**: `nothing`)
"""
@kwdef struct TreeStyle
    guide::Union{Nothing, Face} = nothing
    label::Union{Nothing, Face} = nothing
end

"Tree format with single-line guides."
const tree_format__single = TreeFormat(; guides = :single)

"Tree format with rounded guides."
const tree_format__rounded = TreeFormat(; guides = :rounded)

"Tree format with thick guides."
const tree_format__thick = TreeFormat(; guides = :thick)

"Tree format with double-line guides."
const tree_format__double = TreeFormat(; guides = :double)

"Tree format that uses only ASCII characters."
const tree_format__ascii = TreeFormat(; guides = :ascii)

default_element_theme(::Type{TreeFormat}) = TreeFormat(; guides = :single, indent = 2)
default_element_theme(::Type{TreeStyle}) =
    TreeStyle(; guide = _face(; foreground = :bright_black))
ascii_element_theme(::Type{TreeFormat}) = tree_format__ascii

"""
    struct Tree <: AbstractElement

Element that shows hierarchical data with guide lines.

    Tree(root; kwargs...) -> Tree

Create a tree from `root`, a [`TreeNode`](@ref) or a label for a tree with a single node.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | The root [`TreeNode`](@ref).                                   |
| `layout`  | Width `Fit()`; overflow `:crop`.                               |
| `format`  | [`TreeFormat`](@ref).                                          |
| `style`   | [`TreeStyle`](@ref).                                           |

# Keywords

- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, TreeFormat}`: Shapes. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::TreeStyle`: Faces.
    (**Default**: `TreeStyle()`)
- Any field of [`Layout`](@ref) or [`TreeFormat`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
Tree(TreeNode("src", [TreeNode("text", ["wrap.jl"]), "types.jl"]); guides = :rounded)
```
"""
struct Tree <: AbstractElement
    content::TreeNode
    layout::Layout
    format::TreeFormat
    style::TreeStyle
end

function Tree(
    @nospecialize(root);
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, TreeFormat} = nothing,
    style::TreeStyle = TreeStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(TreeFormat, layout, format, kwargs)
    node = root isa TreeNode ? root : TreeNode(root)
    return Tree(node, lowered_layout, lowered_format, style)
end

function measure_content(el::Tree, ctx::RenderContext)
    fmt = themed_format(el, ctx)
    return _tree__measure(el.content, ctx, 0, fmt.indent)
end

function render_content(
    el::Tree, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    fmt   = themed_format(el, ctx)
    sty   = themed_style(el, ctx)
    lines = StyledLine[]
    empty = _styled("")

    _tree__render!(lines, el.content, ctx, width, empty, empty, fmt, sty)

    return RenderedBlock(lines)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _tree__measure(node::TreeNode, ctx::RenderContext, offset::Int, indent::Int) -> Measurement

Return the measurement of the subtree rooted at `node`, whose label starts `offset`
columns from the left. Each level adds `indent` columns.
"""
function _tree__measure(node::TreeNode, ctx::RenderContext, offset::Int, indent::Int)
    m  = measure(node.label, ctx)
    lo = m.minimum + offset
    hi = m.maximum + offset

    for child in node.children
        cm = _tree__measure(child, ctx, offset + indent, indent)
        lo = max(lo, cm.minimum)
        hi = max(hi, cm.maximum)
    end

    return Measurement(lo, hi)
end

"""
    _tree__render!(lines::Vector{StyledLine}, node::TreeNode, ctx::RenderContext, width::Int, first_prefix::StyledLine, rest_prefix::StyledLine, fmt::TreeFormat, sty::TreeStyle) -> Nothing

Append to `lines` the subtree rooted at `node`, rendered in `width` columns with the
resolved format `fmt` and style `sty`. The first line of the label is preceded by
`first_prefix`; the other lines of the label and all the descendants are preceded by
`rest_prefix`.
"""
function _tree__render!(
    lines::Vector{StyledLine},
    node::TreeNode,
    ctx::RenderContext,
    width::Int,
    first_prefix::StyledLine,
    rest_prefix::StyledLine,
    fmt::TreeFormat,
    sty::TreeStyle,
)
    block = render(node.label, ctx, max(width - textwidth(first_prefix), 1))

    for (i, l) in enumerate(block.lines)
        prefix = i == 1 ? first_prefix : rest_prefix
        push!(lines, _concat(prefix, _apply_face(_rstrip_unstyled(l), sty.label)))
    end

    guides = _TREE_GUIDES[fmt.guides]
    indent = fmt.indent::Int
    n      = length(node.children)

    for (k, child) in enumerate(node.children)
        is_last = k == n
        corner  = is_last ? guides.last : guides.branch
        branch  = string(corner) * string(guides.h)^(indent - 2) * " "
        below   = is_last ? _spaces(indent) : string(guides.v) * _spaces(indent - 1)

        _tree__render!(
            lines,
            child,
            ctx,
            width,
            _concat(rest_prefix, _apply_face(branch, sty.guide)),
            _concat(rest_prefix, _apply_face(below, sty.guide)),
            fmt,
            sty,
        )
    end

    return nothing
end
