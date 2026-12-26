## Description #############################################################################
#
# Character sets for borders and lines.
#
############################################################################################

# Characters of each border shape: corners (top left, top right, bottom left, bottom
# right), horizontal line, and vertical line.
#! format: off
const _BORDERS = (
    rounded = (tl = '╭', tr = '╮', bl = '╰', br = '╯', h = '─', v = '│'),
    single  = (tl = '┌', tr = '┐', bl = '└', br = '┘', h = '─', v = '│'),
    double  = (tl = '╔', tr = '╗', bl = '╚', br = '╝', h = '═', v = '║'),
    thick   = (tl = '┏', tr = '┓', bl = '┗', br = '┛', h = '━', v = '┃'),
    ascii   = (tl = '+', tr = '+', bl = '+', br = '+', h = '-', v = '|'),
)
#! format: on

# Characters that join a horizontal line to the left and to the right side of each border
# shape.
#! format: off
const _BORDER_JUNCTIONS = (
    rounded = (l = '├', r = '┤'),
    single  = (l = '├', r = '┤'),
    double  = (l = '╠', r = '╣'),
    thick   = (l = '┣', r = '┫'),
    ascii   = (l = '+', r = '+'),
)
#! format: on

# Valid border shapes of a panel.
const _BORDER_SHAPES = (:rounded, :single, :double, :thick, :ascii, :none)

# Valid line shapes of rules and dividers.
const _LINE_SHAPES = (:single, :double, :thick, :ascii)

"""
    _titled_line(title, width::Int, fill::Char, alignment::Symbol, line_face, title_face, mark::String) -> StyledLine

Build a horizontal line with the given `width` made of the character `fill`, with `title`
embedded according to `alignment` (`:l`, `:c`, or `:r`) and surrounded by one space on each
side. At least one `fill` character is kept on each side of the title, which is cropped
with the continuation `mark` if necessary. If `title` is `nothing` or does not fit at all,
the line is plain. `line_face` and `title_face` are faces or `nothing`.
"""
function _titled_line(
    title::Union{Nothing, AbstractString},
    width::Int,
    fill::Char,
    alignment::Symbol,
    line_face::Union{Nothing, Face},
    title_face::Union{Nothing, Face},
    mark::String,
)
    width <= 0 && return _styled("")

    # The title needs two fill characters, two spaces, and at least one cell of text.
    budget = width - 4

    if isnothing(title) || isempty(title) || budget < 1
        return _apply_face(string(fill)^width, line_face)
    end

    text      = _crop(first(_split_lines(title)), budget; mark)
    remaining = width - textwidth(text) - 2
    left      = if alignment === :l
        1
    elseif alignment === :r
        remaining - 1
    else
        remaining ÷ 2
    end

    return _concat(
        _apply_face(string(fill)^left, line_face),
        " ",
        _apply_face(text, title_face),
        " ",
        _apply_face(string(fill)^(remaining - left), line_face),
    )
end
