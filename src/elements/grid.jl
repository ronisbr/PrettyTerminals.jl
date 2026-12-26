## Description #############################################################################
#
# Grid container: children placed in rows and columns that share sizes.
#
############################################################################################

public Grid

"""
    struct Grid <: AbstractElement

Container that places its children in rows and columns. Every cell of a column has the
same width and every cell of a row has the same height.

    Grid(children::AbstractMatrix; kwargs...) -> Grid

Create a grid from the matrix `children`, whose entries are converted with
[`element`](@ref). Each child is rendered in its cell following its own layout, so a child
with width `Fill(1)` takes the whole cell and a child with height `Fill(1)` is stretched
to the height of its row.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | Matrix of elements.                                            |
| `layout`  | Width `Fit()`; overflow `:crop`; `gap` as `(; rows, columns)`.  |
| `format`  | `nothing`.                                                     |
| `style`   | `nothing`.                                                     |

# Keywords

- `columns::Union{Nothing, AbstractVector{<:AbstractSize}}`: Width of each column. The
    inner width is distributed among the columns exactly as among the children of an
    [`HStack`](@ref). `nothing` makes every column `Fit()`.
    (**Default**: `nothing`)
- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- Any field of [`Layout`](@ref) can be passed as a flat keyword.

# Extended help

## Throws

- `ArgumentError`: If the length of `columns` differs from the number of columns.

## Examples

```julia
Grid(["a" "b"; "c" "d"]; gap = (; columns = 2), columns = [Fixed(10), Fill(1)])
```
"""
struct Grid <: AbstractElement
    content::Matrix{AbstractElement}
    layout::Layout
    format::Nothing
    style::Nothing
    columns::Vector{AbstractSize}
end

function Grid(
    @nospecialize(children::AbstractMatrix);
    columns::Union{Nothing, AbstractVector{<:AbstractSize}} = nothing,
    layout::Union{Nothing, Layout} = nothing,
    kwargs...,
)
    lowered_layout, _ = _lower_options(Nothing, layout, nothing, kwargs)
    content = Matrix{AbstractElement}(undef, size(children))

    for (i, c) in enumerate(children)
        content[i] = element(c)
    end

    ncols = size(content, 2)

    !isnothing(columns) &&
        length(columns) != ncols &&
        throw(ArgumentError("`columns` must have one size per column ($ncols)."))

    sizes =
        isnothing(columns) ? AbstractSize[Fit() for _ in 1:ncols] :
        collect(AbstractSize, columns)

    return Grid(content, lowered_layout, nothing, nothing, sizes)
end

function measure_content(el::Grid, ctx::RenderContext)
    ms  = _grid__column_measurements(el, ctx)
    gap = _column_gap(el.layout) * max(length(ms) - 1, 0)

    return Measurement(
        sum(m -> m.minimum, ms; init = 0) + gap, sum(m -> m.maximum, ms; init = 0) + gap
    )
end

function render_content(
    el::Grid, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    nrows, ncols = size(el.content)
    (nrows == 0 || ncols == 0) && return _blank_block(0, 0)

    column_gap = _column_gap(el.layout)
    ms         = _grid__column_measurements(el, ctx)
    widths     = _solve_sizes(el.columns, ms, width - column_gap * (ncols - 1))
    rows       = RenderedBlock[]
    children   = el.content
    indices    = LinearIndices(children)

    for i in 1:nrows
        blocks = RenderedBlock[
            _stack__render_child(children, indices[i, j], ctx, widths[j]) for j in 1:ncols
        ]
        row_height = maximum(_block_height, blocks)

        for j in 1:ncols
            # Stretch the children that fill the height of the row.
            if _stack__fills_height(children[i, j])
                blocks[j] = _stack__render_child(
                    children, indices[i, j], ctx, widths[j]; height = row_height
                )
            end

            block     = _align_block(blocks[j], widths[j], :l)
            blocks[j] = _valign_block(block, row_height, :t)
        end

        separator = StyledLine[_styled(_spaces(column_gap)) for _ in 1:row_height]
        push!(rows, _hcat_blocks(blocks, separator))
    end

    row_width = first(rows).width
    separator = StyledLine[_styled(_spaces(row_width)) for _ in 1:_row_gap(el.layout)]

    return _vcat_blocks(rows, separator)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _grid__column_measurements(el::Grid, ctx::RenderContext) -> Vector{Measurement}

Return the measurement of each column of the grid `el`, which is the widest minimum and
the widest maximum among its cells.
"""
function _grid__column_measurements(el::Grid, ctx::RenderContext)
    ms = Measurement[]

    for j in axes(el.content, 2)
        lo = 0
        hi = 0

        for c in view(el.content, :, j)
            m  = measure(c, ctx)
            lo = max(lo, m.minimum)
            hi = max(hi, m.maximum)
        end

        # A column with a fixed size must be measured as such.
        size = el.columns[j]
        push!(
            ms, size isa Fixed ? Measurement(size.value, size.value) : Measurement(lo, hi)
        )
    end

    return ms
end
