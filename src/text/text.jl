## Description #############################################################################
#
# Text primitives that work on annotated strings: split, wrap, crop, align, and pad. All
# widths are display widths (`textwidth`), never numbers of characters.
#
############################################################################################

# Strings with 1 to 128 spaces, which are needed for almost every line.
const _SPACES = String[" "^n for n in 1:128]

"""
    _spaces(n::Int) -> String

Return a string with `n` spaces, or an empty string if `n` is not positive.
"""
function _spaces(n::Int)
    n <= 0 && return ""
    return n <= length(_SPACES) ? _SPACES[n] : " "^n
end

"""
    _split_lines(str::AbstractString; tab_width::Int = 4) -> Vector{StyledLine}

Split `str` at line breaks, keeping the annotations. Carriage returns are dropped and each
tab is replaced by `tab_width` spaces. At least one line is always returned.
"""
function _split_lines(str::AbstractString; tab_width::Int = 4)
    sline = _styled(str)
    plain = sline.string
    lines = StyledLine[]
    start = 1

    for i in eachindex(plain)
        plain[i] == '\n' || continue
        push!(lines, _clean_line(_slice(sline, start, prevind(plain, i)), tab_width))
        start = i + 1
    end

    push!(lines, _clean_line(_slice(sline, start, lastindex(plain)), tab_width))

    return lines
end

"""
    _crop(line::StyledLine, width::Int; mark::String = "") -> StyledLine

Cut `line` so that its display width is at most `width`. If something is removed, `mark` is
appended inside the width budget; it is dropped when the width cannot hold it.
"""
function _crop(line::StyledLine, width::Int; mark::String = "")
    textwidth(line) <= width && return line
    width <= 0 && return _styled("")

    mark_width = textwidth(mark)

    if mark_width >= width
        mark = ""
        mark_width = 0
    end

    # Find the last character that fits before the mark.
    plain  = line.string
    target = width - mark_width
    w      = 0
    last   = 0

    for i in eachindex(plain)
        cw = textwidth(plain[i])
        w + cw > target && break
        w += cw
        last = i
    end

    return _concat(_slice(line, 1, last), mark)
end

"""
    _wrap(line::StyledLine, width::Int) -> Vector{StyledLine}

Break `line` into lines whose display width is at most `width`, which is taken as at least
1. Breaks happen at spaces when possible; a word wider than `width` is split. Spaces around
a break are removed.
"""
function _wrap(line::StyledLine, width::Int)
    width = max(width, 1)
    textwidth(line) <= width && return StyledLine[line]

    plain = line.string
    n     = lastindex(plain)
    lines = StyledLine[]

    start   = 1 # ................................... First byte of the line being assembled
    w       = 0 # ........................................ Width of the line being assembled
    space   = 0 # ................................. Byte index of the last space in the line
    w_space = 0 # ...................................... Width of the line before that space
    i       = 1

    while i <= n
        c  = plain[i]
        cw = textwidth(c)

        if w + cw > width
            if c == ' '
                # The line ends exactly before this space. We skip all the following spaces.
                _wrap__push!(lines, line, start, prevind(plain, i))

                while i <= n && plain[i] == ' '
                    i = nextind(plain, i)
                end

                start, w, space = i, 0, 0
                continue
            end

            if space > 0
                # Break at the last space, moving the current word to the next line.
                _wrap__push!(lines, line, start, prevind(plain, space))
                start = nextind(plain, space)
                w -= w_space + 1
                space = 0
            end

            if w + cw > width && w > 0
                # The word alone does not fit; hence, we must split it.
                _wrap__push!(lines, line, start, prevind(plain, i))
                start, w = i, 0
            end
        end

        if c == ' '
            space, w_space = i, w
        end

        w += cw
        i = nextind(plain, i)
    end

    (start <= n || isempty(lines)) && _wrap__push!(lines, line, start, n)

    return lines
end

"""
    _fit(line::StyledLine, width::Int, alignment::Symbol) -> StyledLine

Return `line` with a display width of exactly `width`: longer lines are cropped and shorter
ones are padded with spaces according to `alignment` (`:l`, `:c`, or `:r`).
"""
function _fit(line::StyledLine, width::Int, alignment::Symbol)
    w = textwidth(line)
    w == width && return line

    if w > width
        line = _crop(line, width)
        w = textwidth(line)
        w == width && return line
    end

    Δ    = width - w
    left = _alignment_offset(Δ, alignment)

    return _concat(_spaces(left), line, _spaces(Δ - left))
end

"""
    _alignment_offset(space::Int, alignment::Symbol) -> Int

Return how many of the `space` free cells go before a content with the given `alignment`:
none for `:l` and `:t`, all for `:r` and `:b`, and half of them for `:c` and `:m`.
"""
function _alignment_offset(space::Int, alignment::Symbol)
    alignment in (:l, :t) && return 0
    alignment in (:r, :b) && return space
    return space ÷ 2
end

"""
    _rstrip_unstyled(line::StyledLine) -> StyledLine

Remove the trailing spaces of `line` that carry no annotation. Styled trailing spaces, such
as those with a background, are kept.
"""
function _rstrip_unstyled(line::StyledLine)
    plain = line.string
    last  = lastindex(plain)

    while last >= 1 && plain[last] == ' ' && !_has_annotation_at(line, last)
        last = prevind(plain, last)
    end

    last == lastindex(plain) && return line

    return _slice(line, 1, last)
end

"""
    _longest_word_width(line::AbstractString) -> Int

Return the display width of the widest sequence of non-space characters in `line`.
"""
function _longest_word_width(line::AbstractString)
    widest = 0
    w = 0

    for c in line
        if c == ' '
            widest = max(widest, w)
            w = 0
        else
            w += textwidth(c)
        end
    end

    return max(widest, w)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _clean_line(line::StyledLine, tab_width::Int) -> StyledLine

Remove a trailing carriage return from `line` and replace each tab by `tab_width` spaces.
"""
function _clean_line(line::StyledLine, tab_width::Int)
    plain = line.string

    if endswith(plain, '\r')
        line  = _slice(line, 1, prevind(plain, lastindex(plain)))
        plain = line.string
    end

    '\t' in plain || return line

    # Rebuild the line piece by piece so that the annotations follow the text.
    parts = Any[]
    start = 1

    for i in eachindex(plain)
        plain[i] == '\t' || continue
        push!(parts, _slice(line, start, prevind(plain, i)), _spaces(tab_width))
        start = i + 1
    end

    push!(parts, _slice(line, start, lastindex(plain)))

    return _concat_all(parts)
end

"""
    _wrap__push!(lines::Vector{StyledLine}, line::StyledLine, first::Int, last::Int) -> Nothing

Push to `lines` the part of `line` between the byte indices `first` and `last` without its
trailing spaces.
"""
function _wrap__push!(lines::Vector{StyledLine}, line::StyledLine, first::Int, last::Int)
    plain = line.string

    while last >= first && plain[last] == ' '
        last = prevind(plain, last)
    end

    push!(lines, _slice(line, first, last))

    return nothing
end
