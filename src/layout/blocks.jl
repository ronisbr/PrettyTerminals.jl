## Description #############################################################################
#
# Operations on rendered blocks: padding, alignment, cropping, and splicing.
#
############################################################################################

"""
    _block_height(block::RenderedBlock) -> Int

Return the number of lines of `block`.
"""
_block_height(block::RenderedBlock) = length(block.lines)

"""
    _blank_lines(width::Int, n::Int) -> Vector{StyledLine}

Create `n` lines of spaces with the given `width`.
"""
function _blank_lines(width::Int, n::Int)
    n <= 0 && return StyledLine[]
    return fill(_styled(_spaces(width)), n)
end

"""
    _blank_block(width::Int, height::Int) -> RenderedBlock

Create a block of spaces with the given `width` and `height`.
"""
function _blank_block(width::Int, height::Int)
    return RenderedBlock(_blank_lines(width, height), max(width, 0), Val(:trusted))
end

"""
    _align_block(block::RenderedBlock, width::Int, alignment::Symbol) -> RenderedBlock

Place `block` inside a rectangle with the given `width` according to `alignment` (`:l`,
`:c`, or `:r`). A block wider than `width` is cropped on the right.
"""
function _align_block(block::RenderedBlock, width::Int, alignment::Symbol)
    width = max(width, 0)
    block.width == width && return block

    lines = StyledLine[_fit(l, width, alignment) for l in block.lines]

    return RenderedBlock(lines, width, Val(:trusted))
end

"""
    _valign_block(block::RenderedBlock, height::Int, alignment::Symbol) -> RenderedBlock

Place `block` inside a rectangle with the given `height` according to `alignment` (`:t`,
`:m`, or `:b`). A block taller than `height` loses its last lines.
"""
function _valign_block(block::RenderedBlock, height::Int, alignment::Symbol)
    height = max(height, 0)
    h = _block_height(block)
    h == height && return block

    if h > height
        return RenderedBlock(block.lines[1:height], block.width, Val(:trusted))
    end

    Δ     = height - h
    above = _alignment_offset(Δ, alignment)
    below = Δ - above
    width = block.width

    lines = vcat(_blank_lines(width, above), block.lines, _blank_lines(width, below))

    return RenderedBlock(lines, width, Val(:trusted))
end

"""
    _background_block(block::RenderedBlock, face::Union{Nothing, Face}) -> RenderedBlock

Apply the `face` beneath every line of the `block`. If `face` is `nothing`, the block is
returned unchanged.
"""
function _background_block(block::RenderedBlock, face::Union{Nothing, Face})
    isnothing(face) && return block
    lines = StyledLine[_apply_face(l, face) for l in block.lines]
    return RenderedBlock(lines, block.width, Val(:trusted))
end

"""
    _inset_block(block::RenderedBlock, insets::Insets) -> RenderedBlock

Surround `block` with the blank space described by `insets`.
"""
function _inset_block(block::RenderedBlock, insets::Insets)
    insets == Insets() && return block

    width = block.width + insets.left + insets.right
    lines = block.lines

    if width > block.width
        left  = _spaces(insets.left)
        right = _spaces(insets.right)
        lines = StyledLine[_concat(left, l, right) for l in lines]
    end

    lines = vcat(_blank_lines(width, insets.top), lines, _blank_lines(width, insets.bottom))

    return RenderedBlock(lines, width, Val(:trusted))
end

"""
    _hcat_blocks(blocks::Vector{RenderedBlock}, separator::Vector{StyledLine}) -> RenderedBlock

Splice `blocks`, which must have the same height, side by side. The `separator` has one
line per line of the blocks and is inserted between each pair of neighbors.
"""
function _hcat_blocks(blocks::Vector{RenderedBlock}, separator::Vector{StyledLine})
    isempty(blocks) && return RenderedBlock(StyledLine[], 0, Val(:trusted))

    height    = _block_height(first(blocks))
    sep_width = isempty(separator) ? 0 : textwidth(first(separator))
    width     = sum(b -> b.width, blocks) + sep_width * (length(blocks) - 1)
    lines     = StyledLine[]

    for i in 1:height
        parts = Any[]

        for (j, b) in enumerate(blocks)
            j > 1 && sep_width > 0 && push!(parts, separator[i])
            push!(parts, b.lines[i])
        end

        push!(lines, _concat_all(parts))
    end

    return RenderedBlock(lines, width, Val(:trusted))
end

"""
    _vcat_blocks(blocks::Vector{RenderedBlock}, separator::Vector{StyledLine}) -> RenderedBlock

Stack `blocks`, which must have the same width, on top of each other. The lines of
`separator` are inserted between each pair of neighbors.
"""
function _vcat_blocks(blocks::Vector{RenderedBlock}, separator::Vector{StyledLine})
    isempty(blocks) && return RenderedBlock(StyledLine[], 0, Val(:trusted))

    lines = StyledLine[]

    for (j, b) in enumerate(blocks)
        j > 1 && append!(lines, separator)
        append!(lines, b.lines)
    end

    return RenderedBlock(lines, first(blocks).width, Val(:trusted))
end

"""
    _append_block!(lines::Vector{StyledLine}, block::RenderedBlock, first_prefix::StyledLine, prefix::StyledLine, face::Union{Nothing, Face}) -> Nothing

Append to `lines` the lines of `block` without their trailing spaces and with the `face`
beneath them. The first one follows `first_prefix`, e.g. the marker of a list, and the
others follow `prefix`.
"""
function _append_block!(
    lines::Vector{StyledLine},
    block::RenderedBlock,
    first_prefix::StyledLine,
    prefix::StyledLine,
    face::Union{Nothing, Face},
)
    for (i, l) in enumerate(block.lines)
        text = _apply_face(_rstrip_unstyled(l), face)
        push!(lines, _concat(i == 1 ? first_prefix : prefix, text))
    end

    return nothing
end
