## Description #############################################################################
#
# Thin layer over StyledStrings.jl. All the code that depends on the internals of annotated
# strings and faces lives in this file, so that changes in that API are absorbed here.
#
############################################################################################

"""
    const StyledLine = AnnotatedString{String}

Type of every line of styled text handled by the package.
"""
const StyledLine = AnnotatedString{String}

"""
    _styled(str::AbstractString) -> StyledLine

Convert `str` to a [`StyledLine`](@ref), keeping its annotations if it has any.
"""
_styled(str::StyledLine) = str
_styled(str::AbstractString) = annotatedstring(str)::StyledLine

"""
    _plain(line::AbstractString) -> String

Return the text of `line` without annotations.
"""
_plain(line::StyledLine) = line.string
_plain(line::AbstractString) = String(line)

"""
    _slice(line::StyledLine, first::Int, last::Int) -> StyledLine

Return the part of `line` between the byte indices `first` and `last`, which must be valid
character indices, keeping the annotations. An empty line is returned if `last < first`.
"""
function _slice(line::StyledLine, first::Int, last::Int)
    last < first && return _styled("")
    return annotatedstring(line[first:last])::StyledLine
end

"""
    _concat(parts...) -> StyledLine

Concatenate the strings `parts` keeping their annotations.
"""
_concat(parts...) = annotatedstring(parts...)::StyledLine

"""
    _apply_face(line::AbstractString, face::Union{Nothing, Face}) -> StyledLine

Apply `face` to the whole `line` beneath its own annotations, so that styling already
present in the text wins. `nothing` leaves the line unchanged.
"""
function _apply_face(line::AbstractString, face::Union{Nothing, Face})
    sline = _styled(line)
    isnothing(face) && return sline
    isempty(sline) && return sline

    # Annotations listed later have priority; hence, the new face goes first.
    annots = copy(annotations(sline))
    pushfirst!(annots, (; region = 1:ncodeunits(sline), label = :face, value = face))

    return AnnotatedString(sline.string, annots)
end

"""
    _face(; kwargs...) -> Face

Create a face with the given attributes, such as `foreground`, `background`, `weight`,
`slant`, `underline`, and `inverse`. Every face that the package itself defines is created
here, so that a change in how faces are built affects only this file.
"""
_face(; kwargs...) = Face(; kwargs...)

# Colors of the 16 named colors, as `0xRRGGBB`, used when a face must become pixels.
const _NAMED_COLORS = (;
    black          = 0x000000,
    red            = 0xcd3131,
    green          = 0x0dbc79,
    yellow         = 0xe5e510,
    blue           = 0x2472c8,
    magenta        = 0xbc3fbc,
    cyan           = 0x11a8cd,
    white          = 0xe5e5e5,
    bright_black   = 0x666666,
    bright_red     = 0xf14c4c,
    bright_green   = 0x23d18b,
    bright_yellow  = 0xf5f543,
    bright_blue    = 0x3b8eea,
    bright_magenta = 0xd670d6,
    bright_cyan    = 0x29b8db,
    bright_white   = 0xffffff,
)

"""
    _face_foreground(face::Union{Nothing, Face}) -> Union{Nothing, UInt32}

Return the foreground color of the `face` as `0xRRGGBB`, or `nothing` if it has none or if
its color is not one of the 16 named colors or an RGB color.
"""
function _face_foreground(face::Union{Nothing, Face})
    isnothing(face) && return nothing

    color = face.foreground
    isnothing(color) && return nothing

    value = color.value

    if value isa Symbol
        haskey(_NAMED_COLORS, value) || return nothing
        return UInt32(_NAMED_COLORS[value])
    end

    return UInt32(value.r) << 16 | UInt32(value.g) << 8 | UInt32(value.b)
end

"""
    _has_annotation_at(line::StyledLine, index::Int) -> Bool

Return whether any annotation of `line` covers the byte `index`.
"""
function _has_annotation_at(line::StyledLine, index::Int)
    return any(a -> index in a.region, annotations(line))
end

"""
    struct _RawEscape

Escape sequences attached to a region of a line, which have no display width. They are
written only when colors are enabled.

# Fields

- `before::String`: Text written before the region.
- `after::String`: Text written after the region.
- `skip_width::Int`: If it is 0, the characters of the region are written without their
    faces between `before` and `after`. Otherwise, the region stands for cells that must
    not be written: if its display width is still `skip_width`, `before` is written and
    the cursor is moved forward over the cells; if the region was cropped, its characters
    are written and the sequences are dropped.
"""
struct _RawEscape
    before::String
    after::String
    skip_width::Int
end

# Label of the annotations that hold a `_RawEscape`.
const _RAW_LABEL = :prettyterminals_raw

"""
    _attach_escape(line::AbstractString, before::String, after::String; kwargs...) -> StyledLine

Attach the escape sequences `before` and `after` to the whole `line`. See
[`_RawEscape`](@ref).

# Keywords

- `skip::Bool`: Whether the cells of the line must be skipped instead of written.
    (**Default**: `false`)
"""
function _attach_escape(
    line::AbstractString, before::String, after::String; skip::Bool = false
)
    sline = _styled(line)
    isempty(sline) && return sline

    raw    = _RawEscape(before, after, skip ? textwidth(sline) : 0)
    annots = copy(annotations(sline))
    push!(annots, (; region = 1:ncodeunits(sline), label = _RAW_LABEL, value = raw))

    return AnnotatedString(sline.string, annots)
end

"""
    _colored_cells(cells::AbstractVector) -> StyledLine

Create a line from `cells`, each of which is a tuple with a character, a foreground color,
and a background color. The colors are given as `0xRRGGBB` or `nothing`.
"""
function _colored_cells(cells::AbstractVector)
    buf    = IOBuffer()
    annots = @NamedTuple{region::UnitRange{Int}, label::Symbol, value::Any}[]
    start  = 1
    i      = 1

    # Consecutive cells with the same colors share one annotation.
    while i <= length(cells)
        _, fg, bg = cells[i]
        j = i

        while j < length(cells) && cells[j + 1][2] == fg && cells[j + 1][3] == bg
            j += 1
        end

        for k in i:j
            print(buf, cells[k][1])
        end

        stop = position(buf)

        if !isnothing(fg) || !isnothing(bg)
            face = if isnothing(bg)
                _face(; foreground = fg)
            elseif isnothing(fg)
                _face(; background = bg)
            else
                _face(; foreground = fg, background = bg)
            end

            push!(annots, (; region = start:stop, label = :face, value = face))
        end

        start = stop + 1
        i     = j + 1
    end

    return AnnotatedString(String(take!(buf)), annots)
end

"""
    _write_line(io::IO, line::StyledLine, color::Symbol) -> Nothing

Write `line` to `io`. Escape sequences are emitted only if `color` is not `:none`.
"""
function _write_line(io::IO, line::StyledLine, color::Symbol)
    if color === :none
        print(io, line.string)
        return nothing
    end

    cio  = IOContext(io, :color => true)
    raws = [a for a in annotations(line) if a.label === _RAW_LABEL]

    if isempty(raws)
        print(cio, line)
        return nothing
    end

    # The regions with raw escape sequences are written one by one, and the text between
    # them is written as usual.
    sort!(raws; by = a -> first(a.region))

    str = line.string
    pos = 1

    for a in raws
        region = a.region
        first(region) < pos && continue

        raw  = a.value::_RawEscape
        stop = thisind(str, last(region))
        part = _slice(line, first(region), stop)

        print(cio, _slice(line, pos, prevind(str, first(region))))

        if raw.skip_width == 0
            print(io, raw.before, part.string, raw.after)
        elseif textwidth(part) == raw.skip_width
            print(io, raw.before, "\e[", raw.skip_width, "C", raw.after)
        else
            print(cio, part)
        end

        pos = nextind(str, stop)
    end

    print(cio, _slice(line, pos, lastindex(str)))

    return nothing
end
