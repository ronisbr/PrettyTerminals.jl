## Description #############################################################################
#
# Conversion of text decorated with ANSI escape sequences to annotated strings. It is used
# to bring the output of other packages into the pipeline, where text must be free of
# escape sequences so that widths can be computed.
#
############################################################################################

# Names of the eight basic ANSI colors, in the order of their codes.
const _ANSI_COLORS = (:black, :red, :green, :yellow, :blue, :magenta, :cyan, :white)

# Names of the eight bright ANSI colors, in the order of their codes.
const _ANSI_BRIGHT_COLORS = (
    :bright_black,
    :bright_red,
    :bright_green,
    :bright_yellow,
    :bright_blue,
    :bright_magenta,
    :bright_cyan,
    :bright_white,
)

"""
    _ansi_to_styled(str::AbstractString) -> StyledLine

Convert `str`, which may contain ANSI escape sequences, to a styled line. The select
graphic rendition sequences (colors and text attributes) become face annotations; every
other escape sequence is removed.
"""
function _ansi_to_styled(str::AbstractString)
    '\e' in str || return _styled(str)

    parts = Any[]
    state = Dict{Symbol, Any}()
    buf   = IOBuffer()
    i     = firstindex(str)
    n     = lastindex(str)

    while i <= n
        c = str[i]

        if c != '\e'
            print(buf, c)
            i = nextind(str, i)
            continue
        end

        # Close the current run of text before the state changes.
        _ansi__flush!(parts, buf, state)

        j = nextind(str, i)

        if j > n || str[j] != '['
            # Not a control sequence introducer; drop the escape character only.
            i = j
            continue
        end

        # Read the parameters up to the final byte of the sequence.
        k = nextind(str, j)

        while k <= n && !('@' <= str[k] <= '~')
            k = nextind(str, k)
        end

        k > n && break
        str[k] == 'm' &&
            _ansi__apply_sgr!(state, SubString(str, nextind(str, j), prevind(str, k)))
        i = nextind(str, k)
    end

    _ansi__flush!(parts, buf, state)

    return _concat_all(parts)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _ansi__flush!(parts::Vector{Any}, buf::IOBuffer, state::Dict{Symbol, Any}) -> Nothing

Move the text accumulated in `buf` to `parts`, annotated with the face described by the
attributes in `state`.
"""
function _ansi__flush!(parts::Vector{Any}, buf::IOBuffer, state::Dict{Symbol, Any})
    text = String(take!(buf))
    isempty(text) && return nothing
    push!(parts, isempty(state) ? text : _apply_face(text, _face(; state...)))
    return nothing
end

"""
    _ansi__apply_sgr!(state::Dict{Symbol, Any}, parameters::AbstractString) -> Nothing

Update the face attributes in `state` with the select graphic rendition `parameters`,
which are the numbers between `ESC [` and `m`.
"""
function _ansi__apply_sgr!(state::Dict{Symbol, Any}, parameters::AbstractString)
    codes = Int[something(tryparse(Int, p), 0) for p in split(parameters, ';')]
    i = 1

    while i <= length(codes)
        code = codes[i]

        if code == 0
            empty!(state)
        elseif code == 1
            state[:weight] = :bold
        elseif code == 2
            state[:weight] = :light
        elseif code == 3
            state[:slant] = :italic
        elseif code == 4
            state[:underline] = true
        elseif code == 7
            state[:inverse] = true
        elseif code == 9
            state[:strikethrough] = true
        elseif code == 22
            delete!(state, :weight)
        elseif code == 23
            delete!(state, :slant)
        elseif code == 24
            delete!(state, :underline)
        elseif code == 27
            delete!(state, :inverse)
        elseif code == 29
            delete!(state, :strikethrough)
        elseif 30 <= code <= 37
            state[:foreground] = _ANSI_COLORS[code - 29]
        elseif 90 <= code <= 97
            state[:foreground] = _ANSI_BRIGHT_COLORS[code - 89]
        elseif code == 39
            delete!(state, :foreground)
        elseif 40 <= code <= 47
            state[:background] = _ANSI_COLORS[code - 39]
        elseif 100 <= code <= 107
            state[:background] = _ANSI_BRIGHT_COLORS[code - 99]
        elseif code == 49
            delete!(state, :background)
        elseif code == 38 || code == 48
            # Extended colors: `5;n` selects from the 256-color palette and `2;r;g;b` is a
            # 24-bit color.
            key  = code == 38 ? :foreground : :background
            mode = get(codes, i + 1, 0)

            if mode == 5
                state[key] = _ansi__palette_color(get(codes, i + 2, 0))
                i += 2
            elseif mode == 2
                rgb = (get(codes, i + 2, 0), get(codes, i + 3, 0), get(codes, i + 4, 0))
                state[key] = StyledStrings.SimpleColor(clamp.(rgb, 0, 255)...)
                i += 4
            end
        end

        i += 1
    end

    return nothing
end

"""
    _ansi__palette_color(index::Int) -> Union{Symbol, StyledStrings.SimpleColor}

Return the color at `index` in the 256-color palette: a named color for the first 16
entries and an RGB color for the color cube and the gray ramp.
"""
function _ansi__palette_color(index::Int)
    index = clamp(index, 0, 255)
    index < 8 && return _ANSI_COLORS[index + 1]
    index < 16 && return _ANSI_BRIGHT_COLORS[index - 7]

    if index < 232
        # Entry of the 6 × 6 × 6 color cube.
        levels  = (0, 95, 135, 175, 215, 255)
        r, rest = divrem(index - 16, 36)
        g, b    = divrem(rest, 6)
        return StyledStrings.SimpleColor(levels[r + 1], levels[g + 1], levels[b + 1])
    end

    gray = 8 + 10 * (index - 232)

    return StyledStrings.SimpleColor(gray, gray, gray)
end
